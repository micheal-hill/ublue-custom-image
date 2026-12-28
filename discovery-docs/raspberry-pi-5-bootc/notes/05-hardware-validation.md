# Hardware validation on a Raspberry Pi 5 (2026-12-06 to 2026-12-14)

Fedora IoT 45 (raw image `20261031.0`) was run by hand on a Pi 5 Model B: rev 1.1, D0 stepping, 8 GB, booting from microSD
and watched over the UART debug connector. The tested fixes then became the `server` variant and the `pi5` feature.
The device's own working notes are kept privately; this file keeps only the generic findings. There are no MACs, IPs or host names here.

## Boot chain: confirmed
- Pi EEPROM → `config.txt` (`kernel=rpi-u-boot.bin`) → U-Boot 2026.10 (EFI) → GRUB (BLS) → kernel 7.2.11-300.fc45.
  `Machine model: Raspberry Pi 5 Model B Rev 1.1`. No kernel panic on F45. The panic seen earlier with an F44 kernel fits
  the known D0 device-tree problem (wrong DTB → pinctrl panic): [U-Boot list](https://lists.denx.de/pipermail/u-boot/2026-March/612672.html).
- The IoT raw image is MBR (dos): `ESP` vfat 501M, `boot` ext4 2G, `root` ext4 3.5G.

## The device tree: the main finding (it contradicts the report's assumption)
- U-Boot prints `Found DTB: Prior firmware`, so the kernel gets the Pi firmware's **downstream** device tree
  (`bcm2712-rpi-5-b.dtb` plus the `bcm2712d0` overlay). That tree has no upstream RP1 `pci-ep-bus` node, so
  `rp1_pci ... Missing of_node` → **no Ethernet, USB or 40-pin GPIO**.
- Why: Fedora's U-Boot looks for `/dtb/$fdtfile` (here `broadcom/bcm2712-d-rpi-5-b.dtb`) on the ESP (upstream
  `efi_load_distro_fdt`) or on any partition (Fedora's `find_fdt_location` patch). On ostree, nothing creates that path:
  ostree copies DTBs into the deployment and writes BLS `fdtdir`, which Fedora's GRUB blscfg ignores. Non-ostree Fedora
  gets a `/boot/dtb` from `20-grub.install`/grubby; IoT/bootc don't.
  Sources: [efi_fdt.c](https://github.com/u-boot/u-boot/blob/v2026.10/lib/efi_loader/efi_fdt.c),
  [efi_bootmgr.c](https://github.com/u-boot/u-boot/blob/v2026.10/lib/efi_loader/efi_bootmgr.c),
  [Fedora U-Boot patch](https://src.fedoraproject.org/rpms/uboot-tools/blob/f45/f/uefi-initial-find_fdt_location-for-finding-the-DT-on-disk.patch),
  [ostree-sysroot-deploy.c](https://github.com/ostreedev/ostree/blob/main/src/libostree/ostree-sysroot-deploy.c),
  [grub2 blscfg patch](https://src.fedoraproject.org/rpms/grub2/blob/rawhide/f/0017-blscfg-add-blscfg-module-to-parse-Boot-Loader-Specif.patch).
- **Fix (tested):** copy `/usr/lib/modules/$kver/dtb/broadcom/bcm2712*.dtb` to `ESP/dtb/broadcom/`. U-Boot then prints
  `Found DTB: broadcom/bcm2712-d-rpi-5-b.dtb` and still applies its fixups (Ethernet MAC, CMA, kaslr-seed). RP1 probes: Ethernet `end0`,
  4 xHCI buses, `pinctrl-rp1`, `pwmchip0`. This is `pi5-dtb-sync.service` in the `pi5` feature. It's a oneshot at boot, so the first
  boot after a kernel update still uses the previous kernel's DTB (an older DTB with a newer kernel has been fine).
- Alternatives considered and not used: a GRUB `devicetree` env var or BLS key (loses the U-Boot fixups, and GRUB disables it
  under Secure Boot); `device_tree=` in `config.txt` (the firmware still applies its downstream overlays).

## Regressions with the kernel's device tree, and their fixes
- **Wi-Fi didn't start:** brcmfmac names its NVRAM after the first root compatible. That is `raspberrypi,5-model-b-d0` with the
  kernel DT, and the F45 image's linux-firmware had no such link. The F45 `brcmfmac-firmware` of 2026-11-24 now ships it.
  The `pi5` feature adds the link only if it's missing. That removes the `firmware_class.path` karg used during testing.
- **Random Wi-Fi MAC each boot:** the kernel DT has no `local-mac-address` for the Wi-Fi chip. This is fixed per device in
  NetworkManager (`wifi.cloned-mac-address`), so it stays outside the image.
- **Fan:** the kernel DT has no `pwm-fan` node or cooling map, so the fan runs at full speed all the time. `pi5-fan` drives RP1 PWM channel 3
  (period 41566 ns, inverted) with the firmware DT's trip points (50 / 60 / 67.5 / 75 °C, 5 °C hysteresis). It was verified under
  load. It fails safe: stopping or crashing leaves the pin low, which means full speed.

## greenboot
- The required check `01_repository_dns_check.sh` resolves Fedora's ostree repo. With no network it failed on each boot, rebooted
  3 times, then logged `Boot counter exhausted but no next-deployment-id set - manual intervention required`. Recovery:
  `grub2-editenv - set boot_success=1; grub2-editenv - unset boot_counter`. The `server` variant disables this check
  (the images update from GHCR, not Fedora's repo). greenboot 0.16.7's units are also disabled by default on fedora-bootc,
  so the variant enables them.

## Root partition growth
- The IoT raw image never grew root (3.5G on a 116 GiB card). It was grown online: `sfdisk -N 3` (`, +`), `partx -u`,
  `resize2fs`. fedora-bootc ships `bootc-generic-growpart.service`, but it has `ConditionVirtualization=vm`.
  The `server` variant drops that condition so the same script runs on bare metal.

## HDMI-CEC (for a later `cec-tv` feature)
- With the kernel DT, vc4 registers `/dev/cec0` and `/dev/cec1` (`vc4-hdmi-0/1`). `cec-ctl --playback --osd-name <name>` from
  `v4l-utils` makes the kernel hold the name with no daemon. libcec clients (`cec-client`, Kodi) clear it when they exit.
  Sources: [kernel CEC docs](https://docs.kernel.org/admin-guide/media/cec.html),
  [v4l-utils](https://packages.fedoraproject.org/pkgs/v4l-utils/v4l-utils/).

## Still unverified
- `bootc switch` from Fedora IoT 45 to `iot-pi` (first called `pi5-server`; next step on the device).
- How the image's `kargs.d` merge with kargs set earlier by `rpm-ostree kargs` (duplicate `console=` entries are possible).
- greenboot rollback through U-Boot + GRUB on the Pi.
- NVMe boot and long-run thermals.
