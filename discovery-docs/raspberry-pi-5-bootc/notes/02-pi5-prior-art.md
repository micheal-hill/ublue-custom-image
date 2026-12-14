# Prior art: Fedora / ostree / bootc image-based systems on the Raspberry Pi 5

Research date: 2026-12-06 (Fedora 45 is the current release). Web research only: GitHub repo
metadata and files were read through the GitHub REST API, COPR data through the COPR API v3,
and everything else with web search and page fetches. Nothing was cloned, built or run.

"Activity" dates are the last commit or push date as GitHub/COPR reported them on 2026-12-06.
Projects with no activity for more than 12 months (before 2025-12-06) are flagged **ABANDONED**.

Source-quality caveat that applies throughout: almost every working Pi 5 bootc project is
young (created 2025-2026), has a single maintainer, has 0-12 GitHub stars, and documents its
own status. Several say outright that parts of their docs or code were written with an AI
assistant (e.g. [hummingbird-rpi5 kernel.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/kernel.md),
[bootupd PR #1073](https://github.com/coreos/bootupd/pull/1073)). "Works" claims below are the
projects' own claims, not independently verified.

## 1. Which projects build bootc / ostree images for the Pi 5, and how do they boot?

### Takeaway
Two boot routes have working Pi 5 bootc examples. (a) **Native Pi firmware, no bootloader:**
a hook on `ostree-finalize-staged.service` copies each deployment's kernel, initramfs, DTBs and
cmdline to the FAT partition and points `os_prefix` in `config.txt` at it. This comes from
AlmaLinux's RPi bootc images plus `kfox1111/rpi-bootc-bootloader`, and was reused by an Arch
image, a Fedora Hummingbird image (stock Fedora 44 kernel) and the "Juniper" images.
(b) **Pi firmware -> U-Boot (EFI) -> GRUB -> BLS:** Fedora's own route, used by a uCore-based
image (`stixes/pi-core`). Here bootc and GRUB work unchanged, but nothing updates the firmware,
U-Boot or DTBs at the ESP root. The UEFI route (`rpi5-uefi`) is effectively dead. No official
Fedora, Fedora IoT, Fedora CoreOS or Universal Blue Pi 5 bootc image exists.

### Cited Findings

#### Summary table (details below)

| Project | What | Last activity | Kernel | Boot chain | Update / rollback integration | Status |
|---|---|---|---|---|---|---|
| [AlmaLinux/bootc-images-rpi](https://github.com/AlmaLinux/bootc-images-rpi) | Official AlmaLinux experimental bootc images for Pi 3/4/5/Zero 2 W; published as `quay.io/almalinuxorg/almalinux-bootc-rpi` | 2026-10-30 | AlmaLinux `raspberrypi2-kernel4` (RPi downstream kernel, AlmaLinux "raspberrypi" repo) | Native Pi firmware, `os_prefix` slots | `rpi-bootc-bootloader` v0.0.8 hook on `ostree-finalize-staged` | Active; "experimental" |
| [kfox1111/rpi-bootc-bootloader](https://github.com/kfox1111/rpi-bootc-bootloader) | The sync hook + tryboot/GPIO fallback | 2026-03-16 (tag v0.0.8) | n/a | Native firmware | Copies BLS entries to FAT, writes `config.txt`/`tryboot.txt` | Active-ish (9 months quiet) |
| [oci-native/archlinux-rpi](https://github.com/oci-native/archlinux-rpi) | Arch Linux ARM bootc image, Pi 5 | 2026-09-20 | ALARM `linux-rpi` PKGBUILD rebuilt against newer `raspberrypi/linux` branch (default `rpi-7.2.y`) | Native firmware | Vendored, patched `rpi-bootc-bootloader` | Active; verified on Pi 5 by author |
| [iamyaash/hummingbird-rpi5](https://github.com/iamyaash/hummingbird-rpi5) | Fedora Hummingbird bootc image, Pi 5 only | 2026-11-30 | **Stock Fedora 44 kernel**, unpatched, re-packed as raw `Image` | Native firmware | Patched `rpi-bootc-bootloader` (`v0.0.8-hb1`) + a `.path` unit for rollback | Active; "Unstable", test project |
| [gnathoi/juniper](https://github.com/gnathoi/juniper) | Ublue-style images (minimal/dev/desktop) on AlmaLinux RPi bootc | 2026-12-05 | AlmaLinux downstream kernel (inherited) | Native firmware | `rpi-bootc-bootloader`, tryboot + health check | Active; Pi 5 microSD tested |
| [stixes/pi-core](https://github.com/stixes/pi-core) | uCore (Fedora CoreOS) bootc image for Pi 4/5 | 2026-11-30 | Fedora CoreOS kernel (via `ucore-minimal`) | Firmware -> U-Boot -> EFI -> GRUB -> BLS | Normal bootc/GRUB; firmware synced manually | Active; personal homelab |
| [tino376dev/rpi5-bootc](https://github.com/tino376dev/rpi5-bootc) | `fedora-iot:45` + Tailscale for a Pi 5 | 2026-12-02 (created that day) | Fedora IoT 45 kernel | Whatever the Fedora IoT raw image uses (not documented) | `bootc switch` from a flashed Fedora IoT raw image | Brand new; Pi 5 boot UNVERIFIED |
| [tempest-concorde/fedora-bootc-pi](https://github.com/tempest-concorde/fedora-bootc-pi) | Headless Pi 4/5 image with Tailscale, built with bootc-image-builder | 2026-10-14 | `fedora-bootc:46` base (README says Hummingbird / ARK kernel: inconsistent) | No Pi-specific boot handling found | Plain bootc | Pi 5 boot UNVERIFIED |
| [mrguitar/fedora-rpi5-bootc](https://github.com/mrguitar/fedora-rpi5-bootc) | fedora-bootc + dwrobel COPR downstream kernel | 2025-02-18 | `kernel-rpi4` from `dwrobel/kernel-rpi` COPR | Unfinished | None | **ABANDONED**; README: "does not yet yeild a working image" |
| [ondrejbudai/fedora-bootc-raspi](https://github.com/ondrejbudai/fedora-bootc-raspi) | The original Fedora bootc Pi workaround (`bootupctl` wrapper) | 2024-05-09 | Fedora kernel | Firmware -> U-Boot -> EFI | Wrapper copies firmware to ESP at install only | **ABANDONED**; broken per supakeen blog |
| [renner0e/fedora-pi-bootc](https://github.com/renner0e/fedora-pi-bootc) | Fedora bootc for **Pi 4**, built on ondrejbudai's work | 2026-11-30 | Fedora kernel | U-Boot route (arm-image-installer `--target=rpi4`) | Plain bootc | Active; Pi 4 only |
| [philbudden/blueberry](https://github.com/philbudden/blueberry) | uCore-inspired server images on Fedora IoT for aarch64 SBCs (Pi 4) | 2026-05-14 | Fedora IoT kernel | Fedora IoT (U-Boot) | `rpm-ostree rebase` | Active-ish; no Pi 5 claim |

#### AlmaLinux/bootc-images-rpi (the reference design)
- Created 2025-07-09, last commit 2026-10-30 "Bump up podman version/os (#25)"; 12 stars — [GitHub API](https://api.github.com/repos/AlmaLinux/bootc-images-rpi), [commits](https://github.com/AlmaLinux/bootc-images-rpi/commits/main).
- README: images are "*experimental*", pre-built at `quay.io/almalinuxorg/almalinux-bootc-rpi`, tested on "several rpi5 versions including 2g, 8g, and 16g", rpi4, rpi3 and Zero 2 W; works: install the raw image, build custom images, "switching the rpi to a custom image with a similar kernel", "devicetree management"; issues: "firmware updating - You may need to perform some manual steps or reimage the pi" and "bootc-image-builder alone isn't enough to build a raw boot image"; warns that low-endurance SD cards wear out fast — [README](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/README.md).
- `10-rpi/Containerfile` builds from `quay.io/centos-bootc/centos-bootc:stream10` with `bootc-base-imagectl build-rootfs`, removes `efibootmgr` from the bootupd manifest, adds the AlmaLinux `raspberrypi` repo, and downloads `rpi-bootc-bootloader` v0.0.8 plus its `ostree-finalize-staged.service.d` drop-in. It also adds brcmfmac WiFi firmware from `RPi-Distro/firmware-nonfree` — [10-rpi/Containerfile](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/10-rpi/Containerfile).
- Kernel manifest installs `raspberrypi2-kernel4`, `raspberrypi2-firmware`, `raspberrypi-sys-mods`, `raspberrypi-userland`, `linux-firmware-raspberrypi` — [10-rpi/kernel.yaml](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/10-rpi/kernel.yaml).
- Default `config.txt` is minimal (`[pi3] arm_64bit=1`, `[pi4] arm_boost=1`, `[all] enable_uart=1`) — [config.txt](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/config.txt).
- The image ships `[composefs] enabled = yes` and `[sysroot] readonly = true` in `prepare-root.conf`, which the Arch project inspected and quoted — [oci-native STATUS.md](https://github.com/oci-native/archlinux-rpi/blob/main/STATUS.md). Not independently checked: UNVERIFIED.

#### kfox1111/rpi-bootc-bootloader (the mechanism everyone reuses)
- "This project enables bootc based images to be booted on Raspberry Pi based hardware without needing UEFI chainloaders"; created 2026-02-18, last commit 2026-03-16, tags up to v0.0.8 — [README](https://github.com/kfox1111/rpi-bootc-bootloader), [API](https://api.github.com/repos/kfox1111/rpi-bootc-bootloader).
- Stated reasons for avoiding chainloaders: poor DT/overlay handling, Pi 5 support lagging "years after release", and no access to tryboot or the header GPIO — [README](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/README.md).
- Mechanism (from the script): a drop-in replaces `ExecStop` of `ostree-finalize-staged.service` with `rpi-bootc-bootloader finalize-staged`. That runs `ostree admin finalize-staged`, then mounts partition 1 of the `/sysroot` disk and, for each `/boot/loader/entries/ostree-{1,2}.conf`, copies `linux`/`initrd`/`options` to `bootc/entries/ostree-N/{vmlinuz,initrd,cmdline.txt}`. It also copies DTBs and overlays from `<deployment>/usr/share/raspberrypi2-kernel*/*/boot/` and an optional `rpi-config.txt` from `/usr/lib/modules/<kver>/`. Finally it generates `config.txt`, `config-bootc-default.txt`, `config-bootc-fallback.txt` and `tryboot.txt` using `os_prefix=bootc/entries/ostree-N/`, `kernel=vmlinuz`, `initramfs initrd followkernel` and `dtparam=watchdog=on` — [rpi-bootc-bootloader script](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/rpi-bootc-bootloader), [drop-in](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/system/ostree-finalize-staged.service.d/rpi-bootc-bootloader.conf).
- Each file is written as temp file + `mv`, and only if it changed (`cmp`), which is not atomic across files on FAT — [script](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/rpi-bootc-bootloader).
- Rollback: with `TRYBOOT=1` in `/etc/rpi-bootc-bootloader/tryboot.conf`, `rpi-bootc-bootloader tryreboot` sets the tryboot flag (`vcmailbox 0x00038064 4 4 1`) and reboots into the staged deployment once. "Failure to boot or a power cycle should return it automatically", and `rpi-bootc-bootloader sync` commits. Holding a button on GPIO6 (header pin 31) to ground at power-on selects the other slot through a `[gpio6=1]` filter — [README](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/README.md), [design.md](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/design.md).
- Design constraints listed by the author: FAT, so "Atomic updates are not supported"; "If supporting all 64bit supporting pi's, then tryboot_a_b=1 doesnt work"; "autoboot.txt does not support includes"; a missing include file is treated as blank; GPIO6 is pulled high by default — [design.md](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/design.md).
- The script finds the FAT partition by replacing the `/sysroot` partition number with 1 (`sed -E 's/[0-9]+$/1/'`), so it assumes the firmware partition is p1 on the same disk — [script](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/rpi-bootc-bootloader).

#### oci-native/archlinux-rpi (Arch, but the best-documented write-up of the design)
- "Arch Linux bootc image for the Raspberry Pi 5, booting through native VideoCore firmware with os_prefix A/B slots"; created 2026-09-11, last commit 2026-09-20 — [repo](https://github.com/oci-native/archlinux-rpi).
- Verified by the author on real hardware: Pi 5 boots in about 20 s, ethernet `end0` and wifi `wld0` work, and `bootc upgrade` pulls from ghcr — [README](https://github.com/oci-native/archlinux-rpi/blob/main/README.md).
- Disk layout is MBR: p1 FAT32 (firmware, `config.txt`, `bootc/entries/`, cloud-init seed), p2 xfs `/boot`, p3 xfs root. "There is no bootc-image-builder involved, since it needs bootupd"; install is `bootc install to-filesystem --bootloader none` — [README](https://github.com/oci-native/archlinux-rpi/blob/main/README.md).
- Kernel: ALARM's `linux-rpi` PKGBUILD rebuilt in CI against a newer `raspberrypi/linux` branch (default `rpi-7.2.y`, about 25 minutes on an arm64 runner) — [README](https://github.com/oci-native/archlinux-rpi/blob/main/README.md).
- Explains why the firmware is the A/B loader: `os_prefix` is stock firmware; `[gpio6=1]` gives a physical fallback button; "The `tryboot` flag plus `dtparam=watchdog=on` reverts a deployment that fails to come up"; "there is no boot loader to update, so nothing needs `bootupd` at all" — [README](https://github.com/oci-native/archlinux-rpi/blob/main/README.md).
- Known quirks: a power cut before the clean-shutdown finalize discards a staged upgrade ("Reboot with the command, not by pulling the plug"); WiFi powersave had to be disabled; composefs is disabled in `prepare-root.conf` "for now" — [README](https://github.com/oci-native/archlinux-rpi/blob/main/README.md). That contradicts its own STATUS.md, which says composefs is "kept on" — [STATUS.md](https://github.com/oci-native/archlinux-rpi/blob/main/STATUS.md).
- STATUS.md explains that `--bootloader none` is incompatible with bootc's experimental `--composefs-backend`, but not with the ostree backend's `[composefs] enabled`. It also says not to ship a UKI, "because a UKI makes bootc select the composefs backend automatically" — [STATUS.md](https://github.com/oci-native/archlinux-rpi/blob/main/STATUS.md). UNVERIFIED against bootc docs.
- STATUS.md rejects U-Boot: it says mainline gained Pi 5 PCIe/RP1 in v2026.07, but `CONFIG_NVME_PCI` is absent from `rpi_arm64_defconfig` — [STATUS.md](https://github.com/oci-native/archlinux-rpi/blob/main/STATUS.md). UNVERIFIED (see section 3 on U-Boot).
- A NixOS variant used the same native-firmware + bootc mechanism; the author found that the earlier Containerfile line "forced the wrong SD host controller driver into its initramfs" — [README](https://github.com/oci-native/archlinux-rpi/blob/main/README.md).

#### iamyaash/hummingbird-rpi5 (closest to "Fedora bootc on Pi 5, native boot, stock Fedora kernel")
- Created 2026-11-14, last commit 2026-11-22; labelled "**Unstable.** This is a test project"; Pi 5 only — [README](https://github.com/iamyaash/hummingbird-rpi5/blob/main/README.md).
- Composition: Hummingbird userspace (`quay.io/hummingbird-community/os-minimal:20261113`), **Fedora 44's kernel** from the base image, and AlmaLinux's Raspberry Pi packages for VideoCore firmware, WiFi/BT firmware and `vcgencmd`/`vcmailbox`. "The Pi boots it straight from its own firmware, with no UEFI, U-Boot or GRUB" — [README](https://github.com/iamyaash/hummingbird-rpi5/blob/main/README.md), [Containerfile ARGs](https://github.com/iamyaash/hummingbird-rpi5/blob/main/Containerfile).
- Self-reported status (Pi 5 8 GB, 2026-11-14): works: firmware boot, SSH, Ethernet, WiFi, Bluetooth, cloud-init, `vcgencmd`, `vcmailbox`, tryboot, watchdog, `bootc upgrade`, `bootc switch`, `bootc rollback`, HDMI. Broken: "a power cut during an update or rollback can leave the Pi unable to boot" — [README](https://github.com/iamyaash/hummingbird-rpi5/blob/main/README.md).
- Changes needed to boot a stock Fedora kernel from Pi firmware: (1) Fedora's `vmlinuz` is EFI zboot (EFI stub + zstd), which "The Pi firmware doesn't" run, so the build extracts the raw arm64 `Image` (about 79 MB) and installs it as `vmlinuz` — [raw-image.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/raw-image.md). (2) Two out-of-tree modules are built against Fedora `kernel-devel` from Koji: `vcio.ko` (for `/dev/vcio`, needed by `vcmailbox`/tryboot) and `8250_bcm7271.ko` (Bluetooth UART) — [kernel.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/kernel.md). (3) Fedora's upstream Pi 5 DTBs live in `/usr/lib/modules/<kver>/dtb/broadcom/` and the D0 one is named `bcm2712-d-rpi-5-b.dtb`, but the firmware looks for `bcm2712d0-rpi-5-b.dtb`, so they are copied and renamed. A fan overlay is also applied, because upstream DTBs have no `pwm-fan` node and the fan runs flat out — [device-trees.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/device-trees.md). (4) The initramfs is rebuilt `--no-hostonly` with `mmc_block`, `sdhci`, `sdhci-pltfm`, `sdhci-brcmstb`, `xfs`, `erofs`, `overlay` — [initramfs.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/initramfs.md). (5) The console karg is changed because the Pi 5 has no `ttyS0` — [kernel.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/kernel.md).
- Adds `rpi-bootc-bootloader-sync.path/.service` to re-sync when ostree changes `/boot/loader` outside an upgrade (e.g. `bootc rollback`). Upstream v0.0.8 only syncs at finalize-staged, so on v0.0.8 "`bootc rollback` isn't safe" — [rpi-bootc-bootloader.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/rpi-bootc-bootloader.md), [tryboot.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/tryboot.md).
- Known issues: the FAT sync "only writes them out to the card at the very end"; in a 2026-11-16 test a power cut mid-sync left "neither boot entry" working, "GPIO6 didn't help", and the card needed reflashing (fsync fix on a branch, not merged). Old DTBs and overlays accumulate on FAT. All Pis share one BT address. Unsigned modules taint the kernel — [known-issues.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/known-issues.md), [README](https://github.com/iamyaash/hummingbird-rpi5/blob/main/README.md).

#### gnathoi/juniper (Ublue-style product on top of AlmaLinux RPi bootc)
- "Opinionated bootc images for Raspberry Pi 4/5 ... layered on the AlmaLinux RPi bootc image in the spirit of Bluefin and Bazzite"; three images (`juniper-minimal`, `juniper`, `juniper-desktop`), cosign-signed, with weekly releases and a reboot window; created 2026-10-09, last commit 2026-11-21 — [README](https://github.com/gnathoi/juniper/blob/main/README.md).
- Pi 5 microSD tested 2026-10-10/17; Pi 5 USB/NVMe, Pi 4, 500, CM4, CM5 untested — [README](https://github.com/gnathoi/juniper/blob/main/README.md).
- "Each update boots once through firmware tryboot and is kept only if the health check passes, else the Pi falls back"; credits `rpi-bootc-bootloader`; "The kernel and Pi firmware arrive when AlmaLinux rebuilds its base image" — [README](https://github.com/gnathoi/juniper/blob/main/README.md).

#### stixes/pi-core (uCore / Fedora CoreOS via U-Boot)
- "A custom uCore (Fedora CoreOS) bootc image for Raspberry Pi"; "runs on a Pi 4 and a Pi 5 Model B — boots, updates and grows unattended"; created 2026-08-23, last commit 2026-10-05 — [README](https://github.com/stixes/pi-core/blob/main/README.md).
- Boot chain: "Pi EEPROM -> config.txt (kernel=rpi-u-boot.bin) -> U-Boot -> U-Boot's EFI layer -> GRUB -> BLS entry -> ostree deployment"; built with `bootc install to-disk` — [README](https://github.com/stixes/pi-core/blob/main/README.md).
- Problems found: firmware/U-Boot/DTB/`config.txt` updates "fall outside bootc entirely, because `bootupd` does not manage the ESP root", so the image carries firmware at `/usr/lib/pi-core/firmware` and has a drift-check service and a manual `pi-core-firmware sync`. The kernel's 2386 DTBs (56-83 MB per deployment) overflowed the 384 MB `/boot` ("No space left on device"), so DTBs were trimmed to Broadcom. Kernel args cannot come from `cmdline.txt` because GRUB owns the command line. FCOS ships no mDNS. Ignition-replacement units were needed under `bootc install` — [README](https://github.com/stixes/pi-core/blob/main/README.md).
- Pi 5: the firmware's `bcm2712*` DTBs lack RP1 child nodes, so `rp1_pci` failed ("Missing of_node") and there was no Ethernet or USB. The image swaps in the kernel's upstream DTBs. A `vc4_hdmi` `-EPROBE_DEFER` loop ("11,587 cycles in 400 seconds") blanked HDMI. Pi 500/CM5 boot without Ethernet/USB because upstream has no DTBs for them — [docs/pi5.md](https://github.com/stixes/pi-core/blob/main/docs/pi5.md).

#### Fedora IoT / Fedora CoreOS / fedora-bootc official status
- Fedora IoT reference platforms list Raspberry Pi 4 (4B/CM4) and Pi 3; no Pi 5 — [iot-docs reference-platforms.adoc](https://github.com/fedora-iot/iot-docs/blob/main/user-docs/modules/ROOT/pages/reference-platforms.adoc).
- Fedora IoT's bootc Pi example says using bootc "currently requires that you have already provisioned a device with Fedora IoT", then uses `bootc switch` to a `fedora-bootc` derived image (last changed 2025-09-26) — [iot-docs fedora-iot-bootc-raspberry-pi-example.adoc](https://github.com/fedora-iot/iot-docs/blob/main/user-docs/modules/ROOT/pages/fedora-iot-bootc-raspberry-pi-example.adoc).
- Fedora CoreOS documents provisioning for the Pi 4 only — [FCOS docs: Provisioning on the Raspberry Pi 4](https://docs.fedoraproject.org/gl/fedora-coreos/provisioning-raspberry-pi4/).
- Fedora bootc base images repo (Fedora Forge) mentions no Raspberry Pi, firmware, U-Boot or board-specific images — [iot/base-images README](https://forge.fedoraproject.org/iot/base-images/raw/branch/main/README.md).
- Fedora's Raspberry Pi wiki: "The Raspberry Pi 3 and 4 are supported in all stable Fedora releases"; Pi 5 not listed — [Fedora wiki Raspberry Pi](https://fedoraproject.org/wiki/Raspberry_Pi) (via search snippet).
- No Fedora 45 accepted Change mentions the Raspberry Pi — [Category:ChangeAcceptedF45](https://fedoraproject.org/wiki/Category:ChangeAcceptedF45) (via search snippet; UNVERIFIED by full read).

#### Universal Blue
- uCore gained arm64 builds: PR #310 "feat: add arm64 / multi-arch builds" merged 2025-11-08, closing issue #15 "Add aarch64 support" — [PR #310](https://github.com/ublue-os/ucore/pull/310), [issue #15](https://github.com/ublue-os/ucore/issues/15).
- uCore PR #458 "remove aarch64 devicetrees that FCOS drops to fit /boot" merged 2026-10-24, after issue #445 "Installation fails due to small `/boot` partition" — [PR #458](https://github.com/ublue-os/ucore/pull/458), [issue #445](https://github.com/ublue-os/ucore/issues/445).
- Issue #222 "Raspberry Pi build action" (opened 2024-11-28) is still open. A 2026-01-31 comment suggests flashing SBBR firmware (pftf/RPi4 etc.) instead — [issue #222](https://github.com/ublue-os/ucore/issues/222).
- No official ublue Pi image found. Community derivatives are `stixes/pi-core` (uCore) and `gnathoi/juniper` (Bluefin-style on AlmaLinux) — see above.

#### Other / smaller
- `kfox1111/testing-bootc-rpi` (last 2026-07-20), `fermino/bootchain-rpi` (created 2026-11-23, no README), `jvanbrunschot/bootc-rpi-cm3`, `zwaffell/raspberry-image-kiosk-bootc`, `tempest-concorde/fw-os` (Pi 4) exist but were not examined in depth — [GitHub search "bootc rpi"](https://github.com/search?q=bootc+rpi&type=repositories).
- `Fedora-for-Raspberry/spin` builds non-ostree Fedora desktop images for Pi 4/5 with a custom RPi kernel ("bump kernel to rpi-7.2.y", 2026-09-19) — [repo](https://github.com/Fedora-for-Raspberry/spin).
- `vholck/pxe-builds`: "Image builds for a network-boot stack: iPXE, U-Boot and UEFI for Raspberry Pi 3/4/5, Fedora CoreOS b..." (pushed 2026-12-06), not examined — [repo](https://github.com/vholck/pxe-builds).

#### UEFI route (worproject/rpi5-uefi and forks)
- worproject/rpi5-uefi README: "End of support notice — This repository is no longer maintained and has been archived"; last push 2025-02-04, last release v0.3 2024-03-16; D0 boards "may require a newer EEPROM firmware, which has been reported to break the graphical output" — [README](https://github.com/worproject/rpi5-uefi). The GitHub "archived" flag is not set (API `archived:false`) — [API](https://api.github.com/repos/worproject/rpi5-uefi). **ABANDONED**.
- NumberOneGit/rpi5-uefi: fork for D0 boards, last release v0.1 (2025-05-07) plus a "test1" pre-release (2025-07-14), last push 2026-08-02. It says Ethernet may work once RP1 bindings land, and that continued work "depends on community participation" — [README](https://github.com/NumberOneGit/rpi5-uefi).
- pftf/RPi4 (Pi 4 only) is healthy: v1.53 2026-08-31, v1.54-rc 2026-11-10 — [releases](https://github.com/pftf/RPi4/releases).

### Inferences
- For a headless Fedora bootc Pi 5 server, the **native-firmware + `rpi-bootc-bootloader`** pattern is the only route with several independent working examples (AlmaLinux, Arch, Hummingbird, Juniper) that exercise `bootc upgrade`/`rollback` on Pi 5 hardware. `hummingbird-rpi5` shows it works with the **stock Fedora 44 kernel**, which is the strongest prior art for a Fedora build.
- The U-Boot/GRUB route keeps bootc fully stock (bootupd, BLS, grub2), but leaves firmware/DTB/U-Boot outside the update path and puts every DTB in `/boot` per deployment. Disk boot also depends on U-Boot PCIe support.
- UEFI (rpi5-uefi) should be avoided: unmaintained upstream, D0 and RP1 problems.
- `rpi-bootc-bootloader` is a 400-line shell script by one person, quiet since March 2026. Downstreams already patch it (hummingbird `v0.0.8-hb1`, Arch "patched copy"). Plan to vendor and own a copy.

### Gaps
- No GitLab projects found. GitLab search was not done separately (only GitHub API search and web search).
- `tino376dev/rpi5-bootc` and `tempest-concorde/fedora-bootc-pi` claim Pi 5 but show no Pi-specific boot handling. Whether they boot a Pi 5 is UNVERIFIED (probably via Fedora's U-Boot path on F45, see section 4).
- The AlmaLinux `raspberrypi2-kernel4` package version/branch was not checked (UNVERIFIED which `rpi-6.x` branch it tracks).
- Could not verify that `fedora.ayshell.dev` / `fedora.yaasharc.me` (Yashwanth Rathakrishnan) and GitHub `iamyaash` are the same person. The blog's 2026-11-13 post says it is starting a Hummingbird Pi 5 image "reusing parts of the AlmaLinux Raspberry Pi kernel", while the repo says it uses Fedora 44's kernel and AlmaLinux firmware packages — [blog](https://fedora.ayshell.dev/posts/bootc/fedora-bootc-rpi5-report-2/).

## 2. COPR / RPM sources for the Raspberry Pi downstream kernel and firmware on Fedora

### Takeaway
Two maintained COPRs matter. `dwrobel/kernel-rpi` packages the **Raspberry Pi downstream
kernel** (6.18.y, with a 16K-page `kernel-rpi5` flavour) for F43-F45 and was last built
2026-11-17. `pbrobinson/a64-kernel` packages the **Fedora kernel plus enablement patches**
(7.3.x) for F43-F45 and rawhide and was last built 2026-11-12. AlmaLinux ships the downstream
kernel in an official repo, and others are dead or EL-only.

### Cited Findings
- **dwrobel/kernel-rpi** (Damian Wrobel): description points to "Fedora on Raspberry Pi with downstream kernel" (RPM Fusion howto); chroots `fedora-43/44/45-aarch64` and `epel-8-aarch64`. Latest builds 2026-11-17: `kernel-rpi5 6.18.62-1.rpi5`, `kernel-rpi4 6.18.62-1.rpi4`, `kernel 6.18.62-1.rpi`. Previous builds 2026-10-21 (6.18.57) — [COPR API project](https://copr.fedorainfracloud.org/api_3/project?ownername=dwrobel&projectname=kernel-rpi), [COPR API builds](https://copr.fedorainfracloud.org/api_3/build/list?ownername=dwrobel&projectname=kernel-rpi&limit=5), [COPR page](https://copr.fedorainfracloud.org/coprs/dwrobel/kernel-rpi).
- A companion `dwrobel/kernel-rpi-testing` COPR exists for testing downstream versions — [COPR page](https://copr.fedorainfracloud.org/coprs/dwrobel/kernel-rpi-testing).
- **dwrobel/bcm283x-firmware-rpi**: `bcm283x-firmware 20260911-1.ae2a7dc` built 2026-09-12 for F43-F45, rawhide, ELN and EPEL8. Previous build 2026-04-13 — [COPR API builds](https://copr.fedorainfracloud.org/api_3/build/list?ownername=dwrobel&projectname=bcm283x-firmware-rpi&limit=5).
- **dwrobel/bcm434xx-firmware-rpi** (WiFi/BT firmware) exists — [COPR page](https://copr.fedorainfracloud.org/coprs/dwrobel/bcm434xx-firmware-rpi). Activity not checked.
- RPM Fusion "Howto/RaspberryPi" (last edited 2026-11-03 by DamianWrobel): COPRs are enabled with priority=50 so the downstream kernel wins. The optional `kernel-rpi5` gives a Pi 5-optimised kernel (e.g. 16K pages) and is auto-installed on F43 images. The kernel is at `/boot/efi/kernel_2712.img` with `/boot/efi/cmdline.txt`, and F42+ images carry `[pi5]` settings in `config.txt`. There are prebuilt F44 and F45 Server/Workstation images. ostree/bootc are not mentioned — [RPM Fusion Howto/RaspberryPi](https://rpmfusion.org/Howto/RaspberryPi).
- **pbrobinson/a64-kernel** (Peter Robinson, Fedora ARM): "A testing kernel for aarch64 HW that may not yet have full upstream support allowing for wider testing and use"; chroots F43/F44/F45/rawhide aarch64. Builds `kernel 7.3.4-300.pr1` 2026-11-12, `7.3.3-300.pr1` 2026-11-07, `7.3.1-200.rp3` 2026-11-02 — [COPR API project](https://copr.fedorainfracloud.org/api_3/project?ownername=pbrobinson&projectname=a64-kernel), [COPR API builds](https://copr.fedorainfracloud.org/api_3/build/list?ownername=pbrobinson&projectname=a64-kernel&limit=5).
- Peter Robinson's first Pi 5 Fedora image (Sept 2025) used "Fedora's kernel with downstream enablement patches" from his COPR; testers saw `6.17.0-0.rc4.36.pr4.fc43` — [Fedora Discussion: Initial Minimal Fedora Image for Raspberry Pi 5](https://discussion.fedoraproject.org/t/initial-minimal-fedora-image-for-raspberry-pi-5/163809).
- supakeen's bootc-on-Pi blog points Pi 5 users to `pbrobinson/a64-kernel` and RPM Fusion for kernels — [supakeen.com](https://supakeen.com/weblog/bootc-on-the-raspberry-pi/).
- **jmontleon/rpi5**: once a Pi 5 kernel built from patches of `github.com/6by9/linux` for Fedora 40 (search snippet) — [COPR page (search result)](https://copr.fedorainfracloud.org/coprs/jmontleon/rpi5). The COPR API now returns "Project jmontleon/rpi5 does not exist" — [COPR API](https://copr.fedorainfracloud.org/api_3/project?ownername=jmontleon&projectname=rpi5). **ABANDONED/deleted**.
- **lucamagrone/el10-pi**: CentOS Stream 10 only. It started as packaging the RPi Foundation kernel, then "shifted to using the Red Hat Linux Kernel with some patches"; it also ships `rpi-eeprom-update`. Recent builds `6.12.0-288..292.rpi64.1` (2026-11-25 to 2026-12-04) all **failed** — [COPR API project](https://copr.fedorainfracloud.org/api_3/project?ownername=lucamagrone&projectname=el10-pi), [COPR API builds](https://copr.fedorainfracloud.org/api_3/build/list?ownername=lucamagrone&projectname=el10-pi&limit=5).
- **elpi4/elrepi4** packages the RPi kernel fork for EL (search snippet; activity not checked) — [COPR page](https://copr.fedorainfracloud.org/coprs/elpi4/elrepi4).
- **AlmaLinux official repo** (not COPR): `raspberrypi2-kernel4`, `raspberrypi2-firmware`, `linux-firmware-raspberrypi`, `raspberrypi-sys-mods`, `raspberrypi-userland` from `mirrors.almalinux.org/mirrorlist/$releasever/raspberrypi` — [AlmaLinux bootc-images-rpi kernel.yaml](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/10-rpi/kernel.yaml), [repo file](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/10-rpi/almalinux-raspberrypi.repo). `hummingbird-rpi5` reuses this repo for firmware on a Fedora base — [README](https://github.com/iamyaash/hummingbird-rpi5/blob/main/README.md).
- Upstream downstream-kernel source: `raspberrypi/linux` default branch is `rpi-6.18.y` (pushed 2026-12-03) — [GitHub API](https://api.github.com/repos/raspberrypi/linux). The Arch project builds `rpi-7.2.y` — [archlinux-rpi README](https://github.com/oci-native/archlinux-rpi/blob/main/README.md).

### Inferences
- Kernel options for a Fedora bootc Pi 5 image, from least to most divergence: (1) **stock Fedora kernel** (works for Pi 5 Model B from F44/F45 per Peter Robinson and hummingbird-rpi5; no audio; Pi 500/CM5 WIP); (2) **pbrobinson/a64-kernel** (Fedora kernel + extra enablement, tracks Fedora versions); (3) **dwrobel `kernel-rpi5`** (full downstream feature set and a 16K page size, but a different kernel lineage, 6.18 LTS-ish versus Fedora's 7.3, and an extra repo in the build).
- The dwrobel kernel installs as `kernel_2712.img` under `/boot/efi`. In a bootc image `/boot/efi` is not managed per deployment, so it would need the same "copy from `/usr/lib/modules` to FAT" hook as above (mrguitar's repo stalled exactly here).
- Neither COPR documents ostree/bootc usage. `kernel-install`/`grubby` hooks that write to `/boot/efi` at RPM install time do not run per deployment on a bootc system.

### Gaps
- Did not verify whether `kernel-rpi5` RPMs place modules and DTBs under `/usr/lib/modules/<kver>/` in a bootc-compatible way (`vmlinuz` + `dtb/` there). UNVERIFIED.
- Did not check what exactly `pbrobinson/a64-kernel` patches beyond Fedora's kernel, or whether Fedora 45's stock kernel already includes them.

## 3. How other image-based distros handle Pi 5 A/B updates, and can tryboot be an ostree/bootc rollback mechanism?

### Takeaway
Everyone who boots the Pi 5 without U-Boot builds on the firmware's **tryboot** one-shot flag
plus `os_prefix` or `autoboot.txt` partition switching. That includes Ubuntu classic
(`piboot-try`), Ubuntu Core (snapd piboot), Home Assistant OS (custom RAUC backend), Bootlin's
RAUC setup, NixOS (`os_prefix` per generation) and the bootc projects above. It works as a
"boot new once, commit if healthy, else fall back" mechanism. Its limits are well documented:
the flag is volatile and cleared on any reset, there is no boot counter or scripting, the Pi 5
EEPROM bootloader itself has no A/B, and the FAT partition is not atomic. Distros that keep
U-Boot (openSUSE, Talos ports, Fedora's own images) use grub/U-Boot rollback instead.

### Cited Findings

#### Raspberry Pi firmware primitives
- `autoboot.txt` is an "optional configuration file placed in the initial boot partition" that picks `boot_partition`, supports `[all]`, `[none]`, `[tryboot]`, and with `tryboot_a_b=1` loads the normal `config.txt` from the tryboot partition. Bootable partitions must be FAT; on Pi 5 they need a `config.txt` — [Raspberry Pi docs config.txt](https://www.raspberrypi.com/documentation/computers/config_txt.html).
- `sudo reboot "0 tryboot"` triggers a tryboot. Tryboot is "a one-time setting", and `/proc/device-tree/chosen/bootloader/tryboot` = 1 shows the current boot is a tryboot — [Raspberry Pi docs](https://www.raspberrypi.com/documentation/computers/config_txt.html).
- `os_prefix` is prepended to kernel, initramfs, `cmdline.txt`, `.dtb` and overlays. If the prefixed kernel and dtb are not found, the firmware ignores the prefix. Overlays come from `${os_prefix}${overlay_prefix}` only if a `README` exists there, otherwise they are shared — [Raspberry Pi docs](https://www.raspberrypi.com/documentation/computers/config_txt.html).
- Pi 5 loads `kernel_2712.img` by default (16K pages), falling back to `kernel8.img`. Pi 5 firmware lives in EEPROM and ignores `start*.elf`/`fixup*.dat`. The firmware checks for a compatible DTB before booting a partition (`os_check=0` disables this) — [Raspberry Pi docs](https://www.raspberrypi.com/documentation/computers/config_txt.html).
- The tryboot flag is "volatile, so it does not survive after power offs" and is cleared on reboot, which "makes it not possible to distinguish sometimes between failed updates and having power-cycled a device". "There is no scripting language for the RPi bootloader". Cold boot is only from the first partition, unless you use `autoboot.txt`, which the doc (older) calls "not officially supported" — [snapd bootloader/piboot.md](https://github.com/canonical/snapd/blob/master/bootloader/piboot.md). The current Raspberry Pi docs do document `autoboot.txt` — [Raspberry Pi docs](https://www.raspberrypi.com/documentation/computers/config_txt.html).
- Useful mailbox calls: `vcmailbox 0x00030064 4 4 0` (get the tryboot flag for next boot), `vcmailbox 0x00038064 4 4 1` (set tryboot) — [rpi-bootc-bootloader design.md](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/design.md).

#### Ubuntu (classic, 25.10+) — `flash-kernel-piboot`
- From 25.10 the boot partition holds `current/`, `new/` and optional `old/` asset folders (kernel `vmlinuz`, `initrd.img`, `cmdline.txt`, DTBs, overlays), each with a `state` file (good/unknown/trying/bad). `flash-kernel` writes only `new/`. `piboot-try-reboot.service` (early) reboots into tryboot. `piboot-try-validate.service` (in `multi-user.target`) runs `/etc/flash-kernel/piboot-validate` and on success renames `current`->`old`, `new`->`current` — [Ubuntu: A/B boot on Ubuntu for Raspberry Pi](https://ubuntu.com/hardware/docs/boards/explanations/piboot-ab/).
- Failure handling: watchdog (`dtparam=watchdog=on`) for pre-kernel hangs; `panic=10` in `cmdline.txt` for kernel/initramfs failures. "On the Pi 5, a corrupted kernel that isn't recognized as Pi 5 compatible can freeze the bootloader", which needs a power cycle. Bootloader assets on Pi 5 live solely in EEPROM, which "does not (currently) have an A/B mechanism" — [Ubuntu piboot-ab](https://ubuntu.com/hardware/docs/boards/explanations/piboot-ab/).
- Ubuntu warns that validation checks depending on external resources (e.g. DHCP) can block valid kernel updates — [Ubuntu piboot-ab](https://ubuntu.com/hardware/docs/boards/explanations/piboot-ab/).

#### Ubuntu Core — snapd "piboot" bootloader
- `os_prefix` points to a folder per kernel snap (`/piboot/ubuntu/pi-kernel_<rev>.snap/`). A refresh writes `tryboot.txt` pointing to the new assets and reboots with "0 tryboot". The new `cmdline.txt` carries `kernel_status=trying`. State lives in CRC'd `piboot.conf` env files that snapd translates into `config.txt`/`tryboot.txt`. The "did it boot" logic runs in the initramfs because the firmware cannot script — [snapd piboot.md](https://github.com/canonical/snapd/blob/master/bootloader/piboot.md).
- Canonical says Pi 5 support was added to Ubuntu Core 24 — [Ubuntu Core 24 docs](https://ubuntu.com/core/docs/uc24) (via search snippet; whether the UC24 pi gadget uses piboot by default is UNVERIFIED).

#### Home Assistant OS — RAUC + tryboot on Pi 5
- HAOS 12 added Pi 5 support — [HA blog 2024-02-26](https://www.home-assistant.io/blog/2024/02/26/home-assistant-os-12-support-for-raspberry-pi-5/).
- Kernel and rootfs are A/B slots (`hassos-kernel0/1`, `hassos-system0/1`); the boot partition is not A/B and is written in place. Pi 5 uses the firmware's tryboot mechanism "through a custom RAUC backend"; a plain `reboot` "starts the old slot again", so use `systemctl reboot`. Other boards use GRUB (`grubenv`, 3 tries) or U-Boot env. "Once the Supervisor has started, it marks the booted slot as good" — [HAOS update system docs](https://contributors.home-assistant.io/os/operating-system/update-system/).

#### Bootlin RAUC on Pi 5 (embedded reference)
- May 2025: skipped U-Boot because it lacked BCM2712 PCIe (needed for NVMe). Used RAUC with a custom backend: A/B vFAT boot + rootfs pairs, `autoboot.txt` `[all]`/`[tryboot]` `boot_partition`, `vcmailbox` to set tryboot. It used the then-undocumented `[boot_partition=N]` conditional (rpi-eeprom 2025-03-10) to select `cmdline.txt`. Slot health is "rather elementary" (booted = good). RAUC PR #1599 (official Pi firmware backend) was pending — [Bootlin: Safe updates using RAUC on Raspberry Pi 5](https://bootlin.com/?p=19769).

#### NixOS — nvmd/nixos-raspberrypi
- Active (pushed 2026-12-04, 709 stars). It manages `/boot/firmware`, and the new generational `kernel` bootloader is the default for Pi 5 installer images — [README](https://github.com/nvmd/nixos-raspberrypi), [API](https://api.github.com/repos/nvmd/nixos-raspberrypi).
- Design: "Generation to be loaded by the Raspberry's firmware is controlled by the `os_prefix` option in `config.txt`"; default `os_prefix=nixos/default/`, and a user can boot an older generation with e.g. `os_prefix=nixos/103-default/`. A motivating problem was that the legacy firmware partition held one set of kernel/DTBs, "making rollback potentially impossible due to DTB mismatch". The tracking issue (#60) is still open — [issue #60](https://github.com/nvmd/nixos-raspberrypi/issues/60), [nixos-generations-builder.sh](https://github.com/nvmd/nixos-raspberrypi/blob/main/modules/system/boot/loader/raspberrypi/generational/nixos-generations-builder.sh).
- NixOS wiki: the stock Pi 5 SD image boots firmware -> U-Boot -> extlinux (via search snippet) — [NixOS wiki Raspberry Pi 5](https://wiki.nixos.org/wiki/NixOS_on_ARM/Raspberry_Pi_5).

#### openSUSE (MicroOS / Tumbleweed)
- Nov 2025: Pi 4-compatible Tumbleweed images and MicroOS "the immutable variant" run on Pi 5. Kernel changes were merged upstream. Boot chain: EEPROM -> U-Boot -> U-Boot EFI -> GRUB2. Not working: booting from disk (U-Boot lacks BCM2712 PCIe), USB in U-Boot/GRUB, some U-Boot hangs; Ethernet fixes pending. Leap Micro "expected" in next releases — [openSUSE News 2025-11-04](https://news.opensuse.org/2025/11/04/raspberrypi5-opensuse/).

#### balenaOS, Talos, Flatcar
- balenaOS on Pi 5 boots a small stage-1 "balena bootloader" kernel that kexecs the final kernel; a forum report describes multi-minute boots from a kexec retry loop — [balena forum](https://forums.balena.io/t/raspberrypi5-stage-1-balena-bootloader-kexec-retry-loop-causes-multi-minute-black-screen-boots/378281) (title and snippet only).
- Talos: the official overlay catalogue covers `rpi_generic` (Pi 4/CM4). Pi 5 is only via unofficial ports, because some SBCs "cannot be officially supported ... due to the need for a custom fork of the Linux kernel" — [siderolabs/overlays](https://github.com/siderolabs/overlays), [Talos unofficial ports](https://docs.siderolabs.com/talos/v1.13/platform-specific-installations/single-board-computers/unofficial.md) (via search snippets).
- Flatcar: no Pi 5 support found (see Gaps).

#### U-Boot status (matters for the Fedora/openSUSE/uCore route)
- "[PATCH v5 0/9] ARM: RPi5: Enable PCIe" was posted June 2026; a reply says it was applied to -next — [u-boot list 2026-June](https://lists.denx.de/pipermail/u-boot/2026-June/621951.html). The Arch project says mainline gained Pi 5 PCIe/RP1 in v2026.07 but NVMe is not in `rpi_arm64_defconfig` — [STATUS.md](https://github.com/oci-native/archlinux-rpi/blob/main/STATUS.md). Release inclusion UNVERIFIED.
- A Fedora 44 user reported `/boot/efi/rpi-u-boot.bin` is the generic `rpi_arm64` build from `uboot-images-armv8-2026.04-2.fc44` — [Fedora Discussion F44 Pi 5 thread p2](https://discussion.fedoraproject.org/t/raspberry-pi-5-images-for-fedora-44/183204?page=2) (user report).

### Inferences
- **Tryboot can serve as a bootc rollback mechanism with greenboot-style semantics.** Stage the deployment; have the sync hook put it in `tryboot.txt` (not `config.txt`); reboot with the tryboot flag. A health check (greenboot `required.d`, or a "boot-complete" target) then promotes it by rewriting `config.txt`. A hang (watchdog), panic (`panic=N`) or power cycle falls back to the old deployment automatically. `rpi-bootc-bootloader` `TRYBOOT=1` + `tryreboot` + `sync` already does this manually, and Juniper automates it with a health check. This is closer to Ubuntu's piboot than to GRUB's `boot_counter`: one try, no counter.
- What tryboot does not cover: (1) the Pi 5 EEPROM bootloader (no A/B, per Ubuntu); (2) the FAT partition itself. A half-written `config.txt`/kernel can break both slots, as hummingbird-rpi5 saw, so writes must be ordered and fsynced: write the new slot dir, fsync, then swap `tryboot.txt`, then `config.txt`. (3) It cannot tell "power cut before try" from "try failed" (snapd).
- An `autoboot.txt` partition A/B (HAOS/Bootlin style, two FAT boot partitions) would make the boot files themselves A/B. It fits ostree poorly because ostree already holds two deployments in one rootfs, but it is an option if FAT corruption becomes the dominant risk.
- Ubuntu's advice (keep validation local, not network-dependent) and HAOS's (use the proper reboot path so tryboot is set) carry over directly.

### Gaps
- Flatcar Container Linux: no evidence of any Raspberry Pi 5 support found (only searched implicitly; no dedicated search). UNVERIFIED either way.
- Did not find documentation of tryboot behaviour when the watchdog fires on Pi 5 specifically. Ubuntu implies it falls back; not tested by me.
- Mender for Pi 5 was not researched.
- No source found combining greenboot with the native-firmware bootc approach (gap; the greenboot integration above is an inference).

## 4. Articles, blog posts and conference talks on Fedora / bootc on the Raspberry Pi 5

### Takeaway
The key writing is by Peter Robinson (Fedora ARM lead): Pi 5 images from Sept 2025 to Fedora 44
(Mar 2026), and in Oct 2026 "worked out of the box on Fedora since the F-44 release" as an MVP,
with Fedora 45 needing no workaround. Bootc-specific write-ups are personal blogs. One Fedora
42/44 bootc-on-Pi 5 report uses rpi5-uefi. supakeen's Pi bootc blog is marked "currently
broken". No Fedora Magazine article or Flock/DevConf/FOSDEM talk about bootc on the Pi 5 was
found.

### Cited Findings
- Peter Robinson, "Initial Minimal Fedora Image for Raspberry Pi 5" (2025-09-08). F43 minimal raw image (rpi5-250907); Fedora kernel with enablement patches from his COPR; Fedora U-Boot (2025.10-rc3) also providing UEFI; microSD only. Works: Ethernet, WiFi, USB (not boot), serial, late HDMI. Not working: rev d0 boards (kernel crash), early display, GPU — [Fedora Discussion](https://discussion.fedoraproject.org/t/initial-minimal-fedora-image-for-raspberry-pi-5/163809), [blog](https://nullr0ute.com/2025/09/initial-minimal-fedora-image-for-raspberry-pi-5/).
- Same thread: 2025-12-25, a missing `/etc/sysconfig/kernel` stopped new kernels becoming default after `dnf update` (now owned by grubby) — [Fedora Discussion](https://discussion.fedoraproject.org/t/initial-minimal-fedora-image-for-raspberry-pi-5/163809).
- Peter Robinson, "Fedora 44 on the Raspberry Pi 5" (2026-03-14): Minimal/KDE/Workstation images; all Pi 5B models revC and revD (1-16 GB). Works: serial, microSD (only OS disk), accelerated HDMI, Ethernet, WiFi, USB (not boot). Not working: Pi 500, CM5, NVMe, thermal, audio, auto CMA. Needs `cma=256M@0M-1024M` — [nullr0ute.com](https://nullr0ute.com/2026/03/fedora-44-on-the-raspberry-pi-5/), [Fedora Discussion](https://discussion.fedoraproject.org/t/raspberry-pi-5-images-for-fedora-44/183204).
- Peter Robinson, "Raspberry Pi 5 on Fedora" (2026-10-27, updated 2026-11-14): Pi 5 "worked out of the box on Fedora since the F-44 release" as a minimum viable product. Fedora 45 needs no boot workaround. Works: 5B all variants, boot from microSD or NVMe (not USB), wired and wireless networking, USB, accelerated graphics, basic thermal/fan, RTC ("all revs with 7.3.5 kernel"), some SPI/I2C. Not working: sound; CM5 and Pi 500 WIP. Links to a bootc-on-Pi 5 blog but does not cover bootc itself; the boot chain is not described — [nullr0ute.com](https://nullr0ute.com/2026/10/raspberry-pi-5-on-fedora/).
- F44 thread follow-ups: Bluetooth not working (user thinks U-Boot passes a stripped DT, disputed); an F44 KDE SD-boot kernel panic report; "Raspberry Pi OS is the only option he has seen that works on the Pi 5" (Aug 2026 user) — [Fedora Discussion p2](https://discussion.fedoraproject.org/t/raspberry-pi-5-images-for-fedora-44/183204?page=2).
- Yashwanth Rathakrishnan, "Getting Fedora bootc to Boot on a Raspberry Pi 5 (and Where It Breaks)" (2026-10-21): Fedora 42 bootc `disk.raw` from bootc-image-builder, plus worproject/rpi5-uefi files copied to the ESP. Device Tree mode stuck in initramfs (no SD); in UEFI mode no Ethernet or WiFi (RP1 needs Pi 5 kernel/DT); USB works — [fedora.ayshell.dev](https://fedora.ayshell.dev/posts/bootc/fedora-bootc-rpi5-report/) (also linked as [fedora.yaasharc.me](https://fedora.yaasharc.me/posts/bootc/fedora-bootc-rpi5-report/) from Peter Robinson's post).
- Same author, "Fedora 44 bootc on the Raspberry Pi 5: Status Update (Still Partially Supported)" (2026-11-13): "Fedora 44 boots and runs well on the Pi 5", still via rpi5-uefi, which is "the main limit". It is starting a Hummingbird image that "removed the UEFI and GRUB components" so "The Pi boots natively with VideoCore instead". Upgrade handling is not described — [fedora.ayshell.dev](https://fedora.ayshell.dev/posts/bootc/fedora-bootc-rpi5-report-2/).
- supakeen, "Bootable containers on the Raspberry Pi" (undated, 2026 examples with `fedora-bootc:44`): opens with "This blogpost is currently broken" because bootc/bootupd changes broke the workaround. Method: copy `bcm283x-firmware` + `uboot-images-armv8` `rpi-u-boot.bin` into `/usr/lib/bootc-rpi-firmware/`, wrap `bootupctl` to copy them to `/boot/efi` on `backend install`, MBR blueprint for Pi 3/Zero 2 W, `image-builder ... raw`. Shown working on Pi 3B+ and Pi 4B; for Pi 5, upstream support is incomplete — [supakeen.com](https://supakeen.com/weblog/bootc-on-the-raspberry-pi/).
- mrguitar's repo links a Pi 4 fedora-bootc blog post — [mrguitar.net/?p=2605](https://mrguitar.net/?p=2605) (not fetched).
- Fedora Hummingbird was announced at Red Hat Summit 2026: a container-based rolling distribution delivered as a bootc OCI image, over 95% of packages from Rawhide, explicitly a proof of concept — [Fedora Magazine](https://fedoramagazine.org/fedora-hummingbird-linux-taking-the-hummingbird-model-to-the-full-os), [Help Net Security 2026-05-13](https://www.helpnetsecurity.com/2026/05/13/fedora-hummingbird-linux/).
- Talks: bootc talks exist at FOSDEM 2025, DevConf.CZ 2025/2026, DevConf.US/IN 2026 and Flock 2026, but none found on the Raspberry Pi — [FOSDEM 2025 bootc talk](https://fosdem.org/schedule/event/fosdem-2025-4513-bootable-containers-and-image-mode-transforming-linux-os-management-with-bootc), [Flock 2026 talk](https://cfp.fedoraproject.org/flock-to-fedora-2026/talk/3PHYFQ/), [DevConf.CZ 2026 talk](https://pretalx.devconf.info/devconf-cz-2026/talk/WNQEYL/).
- Embedded Recipes 2025 had a Yocto/RAUC talk mentioning Pi 5, TRYBOOT and a pending RAUC TRYBOOT PR (search snippet only) — [slides](https://www.slideshare.net/slideshow/refactoring-meta-rauc-community-cleaner-code-better-maintenance-more-machines/279228002).
- A UBOS article claims Fedora 44 has official images for all Pi 5B revisions. That conflicts with the forum, where the maintainer had only tested an original 8 GB and one d0; treat it as unreliable — [ubos.tech](https://ubos.tech/news/fedora-44-now-available-for-raspberry-pi-5-full-guide/), [Fedora Discussion](https://discussion.fedoraproject.org/t/raspberry-pi-5-images-for-fedora-44/183204).

### Inferences
- Fedora's mainline Pi 5 path (F44/F45) is now credible for a headless server on microSD or NVMe with the stock kernel. That cuts the need for a downstream kernel, but Fedora's images boot via U-Boot + GRUB, not native firmware.
- The bootc community has moved away from UEFI and the bootupd wrapper toward native-firmware boot (the ayshell author pivoted; supakeen's method broke).

### Gaps
- Fedora Magazine: found no article on Pi 5 + bootc/IoT/CoreOS.
- Could not read Fedora Docs pages directly: the `docs.fedoraproject.org` bot protection (Anubis) blocked fetches. GitHub doc sources were used instead.
- Flock 2026 / DevConf 2026 recordings were not checked for Pi segments inside general bootc talks.
- Peter Robinson's posts do not state the F45 Pi 5 boot chain or whether F45 images use U-Boot. Presumably they do (as F43/F44 did), but this is UNVERIFIED for F45.

## 5. Documented problems combining ostree/bootc with Pi firmware

### Takeaway
The recurring problems: the Pi firmware only reads FAT, and only from its partition. bootupd
cannot manage files at the ESP root, and the upstream issues and PRs that would fix that are
still open. The kernel, DTBs and initramfs must follow each deployment onto FAT, written
non-atomically. Fedora's kernel packaging (zboot `vmlinuz`, upstream DTB names, host-only
initramfs, thousands of DTBs) does not match what the firmware expects. `config.txt` is shared
mutable state that bootc does not model.

### Cited Findings
- **bootupd cannot manage the ESP root.** Issue #651 "Support for Raspberry Pi firmwares/bootloaders" (2024-05-07) was closed 2025-05-28 as a duplicate of #766 — [bootupd #651](https://github.com/coreos/bootupd/issues/651). #766 "support dynamically extending/adding update payloads" is open (updated 2026-09-20) — [bootupd #766](https://github.com/coreos/bootupd/issues/766). #959 "Support optional update payloads, notably for ARM/AArch64 firmwares" is open — [bootupd #959](https://github.com/coreos/bootupd/issues/959). Note: both the oci-native README and STATUS.md wrongly say #651 is still open — [README](https://github.com/oci-native/archlinux-rpi/blob/main/README.md).
- In #959, an AutoSD developer said Pi 4 builds "just don't work" because bootupd can only install to `/boot/efi/EFI`, not `/boot/efi`. A bootupd maintainer said they had scoped updates to `/EFI/<dir>` "as there could be other things at the root that we should not touch", and proposed root-of-ESP update logic (2025-12-10) — [bootupd #959 comments](https://github.com/coreos/bootupd/issues/959).
- PR #935 "extend-payload-to-esp" (2025-05-27) is open, last updated 2026-03-23 — [bootupd PR #935](https://github.com/coreos/bootupd/pull/935). PR #1073 "efi: Support managing non-EFI components at the ESP root" (2026-03-22) is open. It was tested end-to-end on a Pi 4 with Fedora CoreOS 43 and `bcm2711-firmware`, and it also fixes RPM-name truncation (`bcm2711-firmware` -> `bcm2711`) — [bootupd PR #1073](https://github.com/coreos/bootupd/pull/1073).
- A bootupd comment notes that firmware files "are installed by the rpm" into `/boot/efi`, but the U-Boot binary varies per SoC, so the target device must be known (e.g. `arm-image-installer --target=rpi4`) — [bootupd #651 comments](https://github.com/coreos/bootupd/issues/651).
- **Without bootupd, firmware updates are manual.** AlmaLinux: "firmware updating - You may need to perform some manual steps or reimage the pi" — [AlmaLinux README](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/README.md). pi-core: manual `pi-core-firmware sync`, "Deliberately manual: a bad firmware write bricks the boot" — [pi-core README](https://github.com/stixes/pi-core/blob/main/README.md).
- **Kernel/DTB/initramfs must reach FAT per deployment.** bootc keeps kernels on `/boot` (xfs/ext4) and in `/usr/lib/modules`, while "The Pi firmware can only read the FAT partition", so a hook must copy them or "`bootc upgrade` stages an update that never boots" — [hummingbird-rpi5 rpi-bootc-bootloader.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/rpi-bootc-bootloader.md). By default, `cmdline.txt` points at `/efi/kernel8.img` and must be redirected to the bootc kernel — [mrguitar README](https://github.com/mrguitar/fedora-rpi5-bootc/blob/main/README.md).
- **Non-atomic FAT writes**: a power cut during sync bricked both entries — [hummingbird-rpi5 known-issues.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/known-issues.md). "Atomic updates are not supported" on FAT — [kfox design.md](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/design.md).
- **Rollback must re-sync FAT.** Upstream `rpi-bootc-bootloader` only syncs from `ostree-finalize-staged`, so `bootc rollback` (which only rewrites `/boot/loader`) needs an extra path unit — [hummingbird-rpi5 rpi-bootc-bootloader.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/rpi-bootc-bootloader.md).
- **Staged upgrades need a clean shutdown**: "a power cut discards it" — [archlinux-rpi README](https://github.com/oci-native/archlinux-rpi/blob/main/README.md).
- **Kernel format**: Fedora's aarch64 `vmlinuz` is EFI zboot, which the Pi firmware cannot boot; it must be unpacked to a raw `Image` — [hummingbird-rpi5 raw-image.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/raw-image.md).
- **DTB location and naming**: Fedora puts DTBs in `/usr/lib/modules/<kver>/dtb/broadcom/` with the upstream D0 name `bcm2712-d-rpi-5-b.dtb`; the firmware wants `bcm2712d0-rpi-5-b.dtb` — [hummingbird-rpi5 device-trees.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/device-trees.md). Firmware-supplied downstream DTBs lack the RP1 nodes the upstream kernel needs (no Ethernet/USB), and there is no `upstream-pi5` overlay analogous to Fedora's Pi 4 `dtoverlay=upstream-pi4` — [pi-core docs/pi5.md](https://github.com/stixes/pi-core/blob/main/docs/pi5.md).
- **DTB volume in /boot**: 2386 DTBs (56-83 MB per deployment) filled a 384 MB `/boot` — [pi-core README](https://github.com/stixes/pi-core/blob/main/README.md). uCore merged a fix that removes aarch64 DTBs FCOS drops — [ucore PR #458](https://github.com/ublue-os/ucore/pull/458).
- **Initramfs**: host-only dracut builds omit the Pi 5 SD drivers (`sdhci-brcmstb`, `mmc_block`), so root is not found — [hummingbird-rpi5 initramfs.md](https://github.com/iamyaash/hummingbird-rpi5/blob/main/docs/base-vs-rpi5/initramfs.md). mrguitar's Containerfile regenerates the initrd after swapping kernels ("your computer will thank you by booting now!") — [mrguitar Containerfile](https://github.com/mrguitar/fedora-rpi5-bootc/blob/main/Containerfile).
- **`config.txt` management**: `rpi-bootc-bootloader` regenerates `config.txt` and keeps user settings in `config-bootc-common.txt` (machine-local, not in the image) and per-deployment `rpi-config.txt` from `/usr/lib/modules/<kver>/` (image-provided, follows the deployment) — [kfox design.md](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/design.md), [script](https://github.com/kfox1111/rpi-bootc-bootloader/blob/main/rpi-bootc-bootloader). Under U-Boot/GRUB, `cmdline.txt` edits do nothing, because GRUB builds the command line from BLS — [pi-core README](https://github.com/stixes/pi-core/blob/main/README.md).
- **Overlays and stale files**: old DTBs and overlays accumulate on FAT after kernel changes — [hummingbird-rpi5 README](https://github.com/iamyaash/hummingbird-rpi5/blob/main/README.md). Overlays under `os_prefix` are only per-slot if a `README` exists in the overlay dir — [Raspberry Pi docs](https://www.raspberrypi.com/documentation/computers/config_txt.html), [nixos-raspberrypi #60](https://github.com/nvmd/nixos-raspberrypi/issues/60).
- **Tooling**: bootc-image-builder needs bootupd, so native-firmware projects use `bootc install to-filesystem --bootloader none` with their own partitioning — [archlinux-rpi README](https://github.com/oci-native/archlinux-rpi/blob/main/README.md). `bootc install` fails under qemu on x86, so builds need a native arm64 runner — [hummingbird-rpi5 README](https://github.com/iamyaash/hummingbird-rpi5/blob/main/README.md).
- **Partition table**: Pi 3/Zero 2 W boot ROM reads MBR only; Pi 4 needs updated EEPROM for GPT — [supakeen.com](https://supakeen.com/weblog/bootc-on-the-raspberry-pi/), [pi-core README](https://github.com/stixes/pi-core/blob/main/README.md). The Pi 5 can boot GPT ("GPT image if your PI supports it (RPI5, RPI4)") — [AlmaLinux README](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/README.md).
- **SD wear**: AlmaLinux warns cheap SD/USB can be "used up fast" — [AlmaLinux README](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/README.md).

### Inferences
- A Fedora bootc Pi 5 design needs to decide explicitly: (1) where the firmware-loadable kernel comes from (unpack Fedora's zboot, or ship a downstream `kernel_2712.img`-style raw kernel); (2) where DTBs come from and under what names; (3) who writes FAT, when (finalize-staged, rollback and switch), and how crash-safely (fsync and write ordering); (4) how `config.txt` is split between the image and the machine; (5) whether to use tryboot+watchdog for auto-rollback; (6) how EEPROM/firmware updates are handled. On Pi 5 the firmware is in EEPROM, so only `config.txt`, DTBs and overlays are on FAT, which shrinks the bootupd gap compared with Pi 3/4.
- The upstream fix (bootupd root-of-ESP payloads, #766/#959/#935/#1073) would help the U-Boot route and FAT firmware files, but none of it is merged. Do not wait for it.

### Gaps
- Found no write-up on SELinux labelling or composefs/fs-verity specifics of a native-firmware Fedora bootc Pi 5 setup beyond the Arch STATUS.md discussion.
- No source on how `bootc install` handles a pre-existing FAT p1 that it does not own across `bootc switch` between images with different kernels/DTB layouts (the AlmaLinux README hints at this: "switching ... to a custom image with a similar kernel").
- Greenboot on the native-firmware route: no prior art found.
