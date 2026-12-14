# Raspberry Pi 5 support in Fedora and in mainline Linux and boot firmware (as of 2026-12-06)

Research date: 2026-12-06. Fedora 45 is the current release. Anything dated before about December 2025 is marked **(possibly stale, >12 months)**. Claims I could not confirm from a primary source are marked **UNVERIFIED**.

How the facts were gathered: the kernel commit-to-release mapping comes from the torvalds/linux GitHub mirror. Each commit's "first tag containing it" was read from GitHub's tag-containment view, and release dates come from the kernel.org tag list. Fedora package versions come from Koji, Bodhi, packages.fedoraproject.org and Fedora dist-git, all read on 2026-12-06. U-Boot history comes from the source.denx.de GitLab API.

## Q0. Overall verdict: can an unmodified Fedora 44/45 kernel and boot chain run a Pi 5 as a headless server?

### Takeaway
Mostly yes on Fedora 45, but with no official support. Since Fedora 44, the stock Fedora aarch64 images boot a Pi 5 through the Fedora-packaged chain: EEPROM bootloader, then `config.txt`, then Fedora U-Boot (EFI), then the Fedora kernel. Fedora 45 needs no kernel-argument workaround, and NVMe boot works. The ARM maintainer still calls it a "minimum viable product". The main gaps for a home server:
- No mainline RP1 PWM fan driver, so active fan-curve control probably does not work.
- No USB-disk boot.
- No audio.
- Pi 500/500+ and CM5 are still in progress.
- Fedora's Pi docs, IoT and CoreOS docs do not list the Pi 5 as supported.

### Cited Findings
- Peter Robinson's blog post (posted 2026-10-27, updated 2026-11-14) says "The Raspberry Pi 5 has worked out of the box on Fedora since the F-44 release". It lists these as working: boot from microSD or NVMe ("not USB"), wired and wireless network, "USB from within Linux", accelerated graphics, "Basic thermal/fan", RTC ("all revs with 7.3.5 kernel") and some SPI/I2C. It also says "There's not currently any support for sound", and that 500/CM5 are "still WIP". — [nullr0ute.com, "Raspberry Pi 5 on Fedora"](https://nullr0ute.com/2026/10/raspberry-pi-5-on-fedora/)
- LWN's summary of that post (2026-10-27): Fedora 45 "will work—with caveats—on all variants of the Raspberry Pi Model 5B". The CM5 and Pi 500+ are "still works in progress". — [LWN 1103212](https://lwn.net/Articles/1103212/)
- Fedora 44 needs a temporary workaround: write the image with `arm-image-installer ... --args="cma=256M@0M-1024M"`. Fedora 45 does not. — [nullr0ute.com (2026-10-27)](https://nullr0ute.com/2026/10/raspberry-pi-5-on-fedora/)
- The Fedora quick-docs page still says "The Raspberry Pi 5 is not yet officially supported" (fetched 2026-12-06; the page carries no date). — [docs.fedoraproject.org quick-docs/raspberry-pi](https://docs.fedoraproject.org/en-US/quick-docs/raspberry-pi/)
- The mainline kernel has no RP1 PWM driver: `drivers/pwm/Makefile` on master has no rp1 entry as of v7.4-rc5. The Pi 5 fan is on RP1 PWM1. — [kernel.org drivers/pwm/Makefile](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/drivers/pwm/Makefile); [mainline bcm2712-rpi-5-b.dts (fan_pwm on gpio45, &rp1_pwm1)](https://github.com/torvalds/linux/blob/master/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b.dts)
- Fedora's F44 and F45 aarch64 kernel configs have no `CONFIG_PWM_RP1` entry at all. They do enable `CONFIG_SENSORS_PWM_FAN=m`. — [Fedora kernel-aarch64-fedora.config (f45)](https://src.fedoraproject.org/rpms/kernel/blob/f45/f/kernel-aarch64-fedora.config)

### Inferences
- For a headless podman/quadlet server on a Pi 5 **Model B**, Fedora 45 (kernel 7.3.7) covers the critical paths: Ethernet, USB storage as data disks, NVMe (including boot), SD, Wi-Fi, temperature sensing, watchdog and RTC.
- What is missing or uncertain:
  - Active fan control. "Basic thermal/fan" is not explained. Mainline lacks the PWM driver, and the mainline thermal zone has only a 110 °C critical trip with empty cooling maps, so the fan most likely sits at a fixed or default state.
  - USB boot.
  - Long-term reboot and stability evidence on Fedora specifically.
- "Unmodified Fedora" here means the Fedora 45 packages (kernel, `uboot-images-armv8`, `bcm283x-firmware`/`bcm2712-firmware`). It does not mean "pure upstream". Fedora's U-Boot carries Pi 5 patches that are not yet merged upstream (see Q3). The RTC driver in Fedora's 7.3 kernel appears to be a backport (see Q2).

### Gaps
- No Fedora Change proposal, release-blocking criteria or Bugzilla tracker for the Pi 5 / BCM2712 was found. Official status therefore rests on blog posts and Discussion threads by the Fedora ARM maintainer.
- I found no long-running Fedora 45 user report (weeks of uptime, reboot loops, thermal behaviour under load). Reliability under server load is unconfirmed.

## Q1. What is Fedora's official stance on the Raspberry Pi 5 (F44, F45, F46)?

### Takeaway
The work has a public owner but no official sign-off. Fedora's ARM maintainer builds and ships the Pi 5 enablement in Fedora proper:
- the `bcm2712-firmware` subpackage
- U-Boot Pi 5 patches
- kernel config

He calls Fedora 44 a working MVP and says Fedora 45 works on all Pi 5 Model B variants. Fedora's official docs (quick-docs, IoT reference platforms, CoreOS) still list only the Pi 3, Pi 4 and Zero 2W. I found no Fedora 46 Change proposal for the Pi 5.

### Cited Findings
- **2026-03-14:** Robinson's "Fedora 44 on the Raspberry Pi 5" post released F44 test images (Minimal, KDE, GNOME Workstation).
  - Supported boards: Pi 5B "revC and revD SoCs and 1, 2, 4, 8, or 16GB RAM".
  - microSD was "the only supported OS disk ATM".
  - Wired Ethernet, Wi-Fi, USB (not for OS disks) and HDMI/accelerated graphics worked.
  - Not yet working: NVMe, thermal, audio, Pi 500/CM5, automatic CMA.

  — [nullr0ute.com, Fedora 44 on the Raspberry Pi 5](https://nullr0ute.com/2026/03/fedora-44-on-the-raspberry-pi-5/)
- **2026-03-14:** The matching Fedora Discussion thread opens with the F44 image announcement. On 2026-03-25 the maintainer replied that:
  - fan and thermal control drivers were not in place;
  - NVMe was "high on his list" but not ready;
  - USB works in Linux but USB boot is not supported;
  - he will only add patches that are upstream or upstream-bound.

  On 2026-03-30 he repeated that he only takes reviewed upstream patches. — [Fedora Discussion: Raspberry Pi 5 images for Fedora 44](https://discussion.fedoraproject.org/t/raspberry-pi-5-images-for-fedora-44/183204)
- **2026-10-27:** Robinson's later post says "worked out of the box on Fedora since the F-44 release". F45 needs no workaround. He recommended F45 release candidates, and says Pi 500/CM5 support is coming "moving forward". — [nullr0ute.com (2026-10-27, updated 2026-11-14)](https://nullr0ute.com/2026/10/raspberry-pi-5-on-fedora/)
- **2026-11-03:** Fedora 45 was released after two one-week delays. It shipped with Linux 7.2 at GA. — [Phoronix: Fedora 45 Released](https://phoronix.com/news/Fedora-45-Released); [Fedora Magazine: Announcing Fedora Linux 45](https://fedoramagazine.org/announcing-fedora-linux-45/)
- **2026-03-11:** Fedora's `bcm283x-firmware` package added a **`bcm2712-firmware`** subpackage ("Split out RPi5 bits to a new sub-package"). Its description reads "Firmware for the Raspberry Pi 5 series of devices such as the Raspberry Pi 5B, 500 and CM5". The main `bcm283x-firmware` package `Requires: bcm2712-firmware`. — [bcm283x-firmware.spec (rawhide)](https://src.fedoraproject.org/rpms/bcm283x-firmware/blob/rawhide/f/bcm283x-firmware.spec)
- Fedora's default `config.txt` (shipped to `/boot/efi`) has a `[pi5]` section with `dtoverlay=vc4-kms-v3d-pi5,cma-256` and `max_framebuffers=2`. The shared `[all]`-level defaults are `arm_64bit=1` and `kernel=rpi-u-boot.bin` ("We use U-Boot"). — [bcm283x-firmware config.txt (rawhide)](https://src.fedoraproject.org/rpms/bcm283x-firmware/blob/rawhide/f/config.txt)
- Fedora wiki `Architectures/ARM/Raspberry_Pi` lists Pi 3-series, Pi 4-series (4B, 400, CM4, CM4s) and Zero2W. It does not mention the Pi 5 (fetched 2026-12-06). — [Fedora wiki Architectures/ARM/Raspberry_Pi](https://fedoraproject.org/wiki/Architectures/ARM/Raspberry_Pi)
- The Fedora IoT "Reference Platforms" page lists "Raspberry Pi 4 (4B/CM4)" and "Raspberry Pi 3 (3B/3B+/3CM)" but no Pi 5. It also says "We only actively support UEFI plaforms" (fetched 2026-12-06). — [Fedora IoT Reference Platforms](https://docs.fedoraproject.org/en-US/iot/reference-platforms/)
- Fedora CoreOS documents only "Provisioning Fedora CoreOS on the Raspberry Pi 4", with U-Boot or EDK2. The U-Boot path copies files from the `uboot-images-armv8`, `bcm283x-firmware` and `bcm283x-overlays` RPMs onto the EFI partition. Its example still uses `RELEASE=43`. — [FCOS: Provisioning on the Raspberry Pi 4](https://docs.fedoraproject.org/en-US/fedora-coreos/provisioning-raspberry-pi4/)
- Raspberry Pi 5-specific Fedora packages, all built by the maintainer:
  - `bcm283x-firmware-20261125-1.46c2fa4` is stable in F44, F45 and F46 (Bodhi, submitted 2026-11-27).
  - `uboot-tools` is 2026.04-2.fc44 in F44 and 2026.10-1.fc45 in F45.
  - Rawhide has `uboot-images-armv8` 2027.01-0.4.rc3.fc46.

  — [Bodhi: bcm283x-firmware updates](https://bodhi.fedoraproject.org/updates/?packages=bcm283x-firmware); [packages.fedoraproject.org: uboot-images-armv8](https://packages.fedoraproject.org/pkgs/uboot-tools/uboot-images-armv8/); [Koji build bcm283x-firmware-20261125-1.46c2fa4.fc45](https://koji.fedoraproject.org/koji/buildinfo?buildID=3151796)

### Inferences
- The Pi 5 has de facto "works, maintainer-supported" status in Fedora 44/45. It is not part of release criteria or the documented reference platforms. A regression would not block a Fedora release.
- Fedora IoT and fedora-bootc images for aarch64 use the same kernel, U-Boot and firmware packages. Fedora IoT also requires UEFI, which U-Boot provides. So they should inherit Pi 5 support if those packages (`bcm283x-firmware` and therefore `bcm2712-firmware`, plus `uboot-images-armv8`) land on the ESP. I found no Fedora page stating this for IoT, CoreOS or bootc on the Pi 5.

### Gaps
- No Fedora 46 Change proposal or schedule item for Pi 5 / Pi 500 / CM5 was found. The maintainer only says these will improve "moving forward".
- The Robinson post links a "fedora-bootc on RPi5" user report at `fedora.yaasharc.me/posts/bootc/fedora-bootc-rpi5-report/`. Every fetch attempt failed (connection closed), so its contents are **UNVERIFIED**. Robinson's aside suggests it tested an end-of-life Fedora release.
- I could not confirm the Fedora 44 GA kernel version. A March 2026 user report shows a test kernel `6.19.9-300.pr1.fc44` ([Discussion thread](https://discussion.fedoraproject.org/t/raspberry-pi-5-images-for-fedora-44/183204)).

## Q2. Mainline Linux status for BCM2712 and RP1, and which kernels Fedora ships

### Takeaway
Upstream Pi 5 support arrived piecemeal between 6.11 and 6.18. With 6.18 (2025-11-30), a mainline kernel has every piece a headless server needs: SD, PCIe/NVMe, RP1 with Ethernet and USB, GPIO, Wi-Fi/BT nodes, thermal sensor and watchdog. 6.19 made RP1 part of the base device tree instead of an overlay. 7.1 and 7.2 added Ethernet robustness fixes. As of v7.4-rc5 (2026-12-06), mainline still lacks:
- the RP1 PWM (fan) driver: its DT node and binding are already in 7.4;
- any fan cooling map in the DT;
- audio;
- Pi 500/CM5 device trees.

The Pi 5 RTC driver lands in 7.4. Fedora 44 and 45 both ship kernel 7.3.7.

### Cited Findings
Each item below gives the first mainline release containing the change, the commit, and its link.

**Kernel release dates:** 6.11 2024-09-15, 6.12 2024-11-17, 6.14 2025-03-24, 6.15 2025-05-25, 6.16 2025-07-27, 6.17 2025-09-28, 6.18 2025-11-30, 6.19 2026-02-08, 7.0 2026-04-12, 7.1 2026-06-14, 7.2 2026-08-16, 7.3 2026-10-18. 7.4 is at -rc5. — [kernel.org torvalds/linux refs/tags](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/refs/tags)

**Base SoC, SD and display**
- **6.11:** `mmc: sdhci-brcmstb: Add BCM2712 support` (SD/eMMC host). — [78d08697e393](https://github.com/torvalds/linux/commit/78d08697e393)
- **6.12:** `arm64: dts: broadcom: Add minimal support for Raspberry Pi 5` (serial and SD only). — [faa3381267d0](https://github.com/torvalds/linux/commit/faa3381267d0); [Phoronix: Initial Raspberry Pi 5 support submitted for Linux 6.12](https://phoronix.com/news/Linux-6.12-RPi5-More-X1-Laptops) **(possibly stale, >12 months)**
- **6.14:**
  - `Add DT for D-step version of BCM2712`. — [44839e2ac8ec](https://github.com/torvalds/linux/commit/44839e2ac8ec)
  - `Add firmware clocks and power nodes to Pi5 DT`. — [568680a0c847](https://github.com/torvalds/linux/commit/568680a0c847)
  - `drm/vc4: drv: Support BCM2712`, the display pipeline. — [626ffc5f87c7](https://github.com/torvalds/linux/commit/626ffc5f87c7)

**PCIe**
- **6.15:** `PCI: brcmstb: Add BCM2712 support`. — [377bced88c32](https://github.com/torvalds/linux/commit/377bced88c32)
- **6.15:** `irqchip: Add Broadcom BCM2712 MSI-X interrupt controller` (MIP). — [32c6c054661a](https://github.com/torvalds/linux/commit/32c6c054661a)
- **6.16:** `arm64: dts: broadcom: bcm2712-rpi-5-b: Enable PCIe DT nodes`. — [7f55c25d978e](https://github.com/torvalds/linux/commit/7f55c25d978e)

**RP1 core (6.17)**
- `misc: rp1: RaspberryPi RP1 misc driver`. — [49d63971f963](https://github.com/torvalds/linux/commit/49d63971f963)
- `clk: rp1`. — [6486341721a2](https://github.com/torvalds/linux/commit/6486341721a2)
- `pinctrl: rp1: Implement RaspberryPi RP1 gpio support`. — [4732f079cd19](https://github.com/torvalds/linux/commit/4732f079cd19)
- `Add board DTS for Rpi5 which includes RP1 node`. — [d4c6c8f8adca](https://github.com/torvalds/linux/commit/d4c6c8f8adca)
- Broadcom's 6.17 pull describes this as adding "the RP1 clock, pinctrl/pinconf/gpio and misc driver to bind them all". — [linux-arm-kernel: Broadcom drivers changes for 6.17](https://lists.infradead.org/pipermail/linux-arm-kernel/2025-July/1040757.html) **(possibly stale, >12 months)**

**Ethernet, USB, Wi-Fi/BT, pin control (6.18)**
- `net: cadence: macb: Add support for Raspberry Pi RP1 ethernet controller`. — [dc110d1b2356](https://github.com/torvalds/linux/commit/dc110d1b2356)
- `arm64: dts: broadcom: Enable RP1 ethernet for Raspberry Pi 5`. — [43456fdfc014](https://github.com/torvalds/linux/commit/43456fdfc014)
- `arm64: dts: broadcom: rp1: Add USB nodes` (RP1 DWC3 xHCI). — [b11aa9565f80](https://github.com/torvalds/linux/commit/b11aa9565f80)
- `bcm2712: Add second SDHCI controller node` (sdio2, Wi-Fi). — [55ec7b1b9726](https://github.com/torvalds/linux/commit/55ec7b1b9726)
- `bcm2712: Add UARTA controller node` (the Bluetooth UART). — [72323b141691](https://github.com/torvalds/linux/commit/72323b141691)
- `pinctrl: bcm: Add STB family pin controller driver`. — [657cbf9b24ba](https://github.com/torvalds/linux/commit/657cbf9b24ba)
- **6.18-rc7 fix:** `Assign clock rates in eth node for RPi5`. — [a7da9c6a2fc0](https://github.com/torvalds/linux/commit/a7da9c6a2fc0)

**Later changes (6.19 to 7.4)**
- **6.19-rc5 (fix):**
  - `misc: rp1: drop overlay support`. — [ce26f588c831](https://github.com/torvalds/linux/commit/ce26f588c831)
  - `arm64: dts: broadcom: rp1: drop RP1 overlay`. — [9a96cc8bbeef](https://github.com/torvalds/linux/commit/9a96cc8bbeef)
  - RP1 is now described directly in the board DT.
- **7.1:**
  - `net: cadence: macb: enable EEE for Raspberry Pi RP1`. — [92ba3307431a](https://github.com/torvalds/linux/commit/92ba3307431a)
  - `rp1: add i2c controller`. — [531f5a97394b](https://github.com/torvalds/linux/commit/531f5a97394b)
  - **7.1-rc6:** `misc: rp1: Send IACK on IRQ activate to fix kdump/kexec`. — [367704171536](https://github.com/torvalds/linux/commit/367704171536)
- **7.2:** `net: macb: add TX stall timeout callback to recover from lost TSTART write`. — [e438ec3e9e95](https://github.com/torvalds/linux/commit/e438ec3e9e95)
  - Background: an April 2026 net-next RFC described a TX stall on BCM2712/RP1 and said a handshake used downstream "is not present in mainline". — [netdev RFC, Apr 2026](https://ratatoskr.run/netdev/2026/04/3528750/t)
- **7.4-rc1:**
  - `arm64: dts: broadcom: rpi-5: Add RP1 PWM node`. — [44aea8d7016e](https://github.com/torvalds/linux/commit/44aea8d7016e)
  - `rp1: add spi controller`. — [aa54b0543798](https://github.com/torvalds/linux/commit/aa54b0543798)
- **7.4-rc2:** `dt-bindings: pwm: Add Raspberry Pi RP1 PWM controller`. — [b08bd567165d](https://github.com/torvalds/linux/commit/b08bd567165d)

**RP1 PWM (fan) driver: not merged**
- `drivers/pwm/Makefile` on mainline master has no rp1 entry (checked 2026-12-06). — [kernel.org drivers/pwm/Makefile](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/drivers/pwm/Makefile)
- The "Add RP1 PWM controller support" series reached v8 in September 2026. An automated review of v8 (2026-09-08) flagged a use-after-free risk, 64-bit division on 32-bit builds and a module-unload problem. — [linux-pwm v8 thread](https://ratatoskr.run/linux-pwm/2026/09/17531114/t)
- A Raspberry Pi engineer said on 2026-03-04 that "The mainline kernel is missing lots of RP1 support". Upstream had insisted on applying RP1 as an overlay; "Now that we seem to have passed that hurdle the rest should go quicker, but it will still take a while". — [raspberrypi/linux issue #7264](https://github.com/raspberrypi/linux/issues/7264)

**What the current mainline DT contains** (master, fetched 2026-12-06)
- `bcm2712.dtsi` has:
  - a watchdog/power-management node `compatible = "brcm,bcm2712-pm", "brcm,bcm2835-pm-wdt"` with `system-power-controller` (reboot/poweroff);
  - PSCI;
  - a thermal sensor `brcm,bcm2711-thermal` (AVS monitor);
  - a `cpu-thermal` zone whose only trip is a **110 °C critical trip**, with **empty `cooling-maps`**;
  - `bcm2712-pcie` controllers;
  - two SDHCI controllers;
  - V3D/VC6 and an RNG.

  — [bcm2712.dtsi (master)](https://github.com/torvalds/linux/blob/master/arch/arm64/boot/dts/broadcom/bcm2712.dtsi)
- `bcm2712-rpi-5-b-base.dtsi` enables:
  - `sdio2` with a `brcm,bcm4329-fmac` Wi-Fi child;
  - `uarta` with a `brcm,bcm43438-bt` Bluetooth child;
  - `pcie1` and `pcie2`;
  - the SoC USB block, HDMI and a GPIO power button;
  - firmware clocks/reset/power.

  It has no RTC, pwm-fan or extra cooling device. — [bcm2712-rpi-5-b-base.dtsi (master)](https://github.com/torvalds/linux/blob/master/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi)
- `bcm2712-rpi-5-b.dts` places RP1 under `pcie2` (`compatible = "pci1de4,1"`, including `rp1-common.dtsi`). It enables RP1 Ethernet (`raspberrypi,rp1-gem`, RGMII-ID PHY), `rp1_usb0`/`rp1_usb1`, `rp1_pwm1` with a `fan_pwm_default_state` pin config on gpio45, plus SPI and I2C pin setups. — [bcm2712-rpi-5-b.dts (master)](https://github.com/torvalds/linux/blob/master/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b.dts)
- `bcm2712-d-rpi-5-b.dts` (D0 stepping) includes the B DTS and overrides:
  - compatible `"raspberrypi,5-model-b-d0", "brcm,bcm2712-d0"`;
  - pinctrl `brcm,bcm2712d0-pinctrl` and `brcm,bcm2712d0-aon-pinctrl` at different register offsets;
  - the uart10 interrupt.

  — [bcm2712-d-rpi-5-b.dts (master)](https://github.com/torvalds/linux/blob/master/arch/arm64/boot/dts/broadcom/bcm2712-d-rpi-5-b.dts)
- The only Pi 5-family board DTs in mainline `arch/arm64/boot/dts/broadcom/` are `bcm2712-rpi-5-b.dts` and `bcm2712-d-rpi-5-b.dts`. There is nothing for the Pi 500, 500+ or CM5. — [arch/arm64/boot/dts/broadcom (master)](https://github.com/torvalds/linux/tree/master/arch/arm64/boot/dts/broadcom)

**RTC**
- Mainline commit `rtc: Add Raspberry Pi 5 RTC driver` (drivers/rtc/rtc-raspberrypi.c) is dated 2026-10-19, after 7.3 was released on 2026-10-18, so it lands in 7.4. `RTC_DRV_RPI` is in mainline `drivers/rtc/Kconfig`. — [kernel.org log: drivers/rtc/rtc-raspberrypi.c](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/log/drivers/rtc/rtc-raspberrypi.c)

**Fedora kernel versions** (read 2026-12-06)
- F44 is at `kernel-7.3.7-200.fc44` and F45 at `kernel-7.3.7-300.fc45`; per Koji, both builds completed on 2026-12-01 and are the latest builds tagged into `f44-updates` and `f45-updates`.
- Rawhide/F46 is at `7.4.0-0.rc5…fc46`.
- F45 shipped Linux 7.2 at GA.

— [packages.fedoraproject.org: kernel](https://packages.fedoraproject.org/pkgs/kernel/kernel/); [Phoronix: Fedora 45 Released](https://phoronix.com/news/Fedora-45-Released)

**Fedora F44/F45 aarch64 kernel config** has these Pi 5-relevant options enabled:
- RP1: `CONFIG_MISC_RP1=m`, `CONFIG_COMMON_CLK_RP1=m`, `CONFIG_PINCTRL_RP1=m`, `CONFIG_PINCTRL_BRCMSTB=y`
- Ethernet: `CONFIG_MACB=m`
- PCIe: `CONFIG_PCIE_BRCMSTB=y`, `CONFIG_BCM2712_MIP=y`, `CONFIG_RESET_BRCMSTB(_RESCAL)=y`
- Storage: `CONFIG_MMC_SDHCI_BRCMSTB=m`, `CONFIG_BLK_DEV_NVME=m`
- USB: `CONFIG_USB_DWC3=m`
- Wi-Fi/BT: `CONFIG_BRCMFMAC(_SDIO)`, `CONFIG_BT_HCIUART_BCM=y`
- Thermal, watchdog, RTC, cpufreq: `CONFIG_BCM2711_THERMAL=m`, `CONFIG_BCM2835_WDT=m`, `CONFIG_RTC_DRV_RPI=m`, `CONFIG_ARM_RASPBERRYPI_CPUFREQ=m`
- Display: `CONFIG_DRM_VC4/V3D=m`
- Fan: `CONFIG_SENSORS_PWM_FAN=m`; there is **no** `CONFIG_PWM_RP1` line.

— [kernel-aarch64-fedora.config (f45)](https://src.fedoraproject.org/rpms/kernel/blob/f45/f/kernel-aarch64-fedora.config); [kernel-aarch64-fedora.config (f44)](https://src.fedoraproject.org/rpms/kernel/blob/f44/f/kernel-aarch64-fedora.config)

**Third-party reports**
- A Raspberry Pi forum user built mainline v6.18.0 with working Ethernet and USB on a rev 1.0 Pi 5, but not on a rev 1.1 board. — [RPi forums: Pi 5 rev 1.0 x rev 1.1 – mainline v6.18.0](https://forums.raspberrypi.com/viewtopic.php?t=394796) (post date **UNVERIFIED**, probably around December 2025)
- A user on Debian kernel `6.18.3+deb14-arm64` reported no fan operation. — [raspberrypi/linux #7264](https://github.com/raspberrypi/linux/issues/7264)

### Inferences
- Fedora 44/45's 7.3.7 kernels contain every upstream piece through 7.3. That includes the 7.1 kexec fix and the 7.2 MACB TX-stall recovery, both relevant to server uptime.
- `CONFIG_RTC_DRV_RPI=m` appears in Fedora's 7.3 config, and Robinson says "RTC (all revs with 7.3.5 kernel)". Together these suggest Fedora backported the upstream-accepted RTC driver ahead of 7.4. This is consistent with his "upstream or upstream-bound only" policy; the specific Fedora patch is not checked.
- Fan control is the one hardware gap that matters for a headless server:
  - Upstream has the RP1 PWM DT node but no driver.
  - Fedora does not build one.
  - The mainline thermal zone has no active cooling map.
  - A Pi 5 under sustained container load will therefore rely on firmware/default fan behaviour and CPU thermal throttling. A March 2026 F44 report said the fan ran constantly; another said it was inactive. A case with passive cooling, or a fan wired to 5 V, avoids the issue.
- Watchdog/reboot is present upstream (bcm2835-pm-wdt with BCM2712 compatible, and PSCI). Fedora enables `BCM2835_WDT`. I found no reboot-specific failure reports for Fedora 45.

### Gaps
- I did not determine which mainline release first added the `brcm,bcm2712-pm` watchdog node, the `cpu-thermal` zone, or the Wi-Fi (`brcm,bcm4329-fmac`) child node. They are present in master; the dates were not mapped.
- I did not confirm whether the RP1 PWM driver is queued in linux-next or the PWM maintainer tree for 7.5.
- I did not check which Pi 5 patches Fedora's kernel carries beyond upstream (e.g. the RTC backport) against the Fedora kernel-ark tree.
- I found no source on whether CPU frequency scaling (`raspberrypi-cpufreq` via firmware clocks) actually works on the Pi 5 with the mainline DT; it is **UNVERIFIED**.

## Q3. Boot firmware: how to get from the Pi 5 EEPROM to a Fedora kernel

### Takeaway
On the Pi 5, the second-stage firmware lives in the EEPROM, not in `start*.elf`. It reads `config.txt` from a FAT partition and loads whatever `kernel=` names. Fedora uses option (b), with Fedora-patched U-Boot:
- `kernel=rpi-u-boot.bin` (U-Boot's generic `rpi_arm64` build from `uboot-images-armv8`) provides EFI;
- GRUB/the Fedora kernel follow;
- Pi 5 DTBs come from the `bcm2712-firmware` subpackage on the ESP.

Upstream U-Boot has gained:
- Pi 5 basic support;
- D0 multi-FDT selection (2026.04);
- BCM2712 PCIe (2026.07);
- an NVMe inbound-offset fix (2026.10).

It still has no RP1 USB/Ethernet, so there is no USB boot and no network boot through U-Boot. The worproject UEFI firmware (option c) is archived and unsuitable. Option (a), the firmware loading a Fedora kernel directly, is technically possible but not how Fedora works.

### Cited Findings
**Raspberry Pi firmware behaviour** (from the Raspberry Pi `config.txt` documentation, fetched 2026-12-06)
- The Pi 5, 500, 500+ and CM5 firmware defaults to loading `kernel_2712.img`.
- The Pi 5 firmware "is stored within the bootloader EEPROM image", and these boards "ignore the `start*.elf` and `fixup*.dat` files".
- "Raspberry Pi 5 requires a `config.txt` file to be present to indicate that the partition is bootable".
- `arm_64bit` is ignored because the Pi 5 only runs 64-bit.
- `os_check` (default `1`): "On Raspberry Pi 5 the firmware automatically checks for a compatible Device Tree file" before booting.
- `auto_initramfs`/`initramfs` are supported but not officially supported by Raspberry Pi.
- `pciex4_reset` controls the RP1 PCIe reset before OS start.

— [raspberrypi.com: config.txt](https://www.raspberrypi.com/documentation/computers/config_txt.html)

**(d) What Fedora ships**
- Fedora `config.txt`: `arm_64bit=1`, `kernel=rpi-u-boot.bin` ("We use U-Boot"), `enable_uart=1`, and a `[pi5]` section with `dtoverlay=vc4-kms-v3d-pi5,cma-256`. A comment says HAT overlays require using "firmware provided device tree, not kernel". — [bcm283x-firmware config.txt](https://src.fedoraproject.org/rpms/bcm283x-firmware/blob/rawhide/f/config.txt)
- Fedora `bcm2712-firmware-20261125-1.46c2fa4` (F44/F45/F46) installs these DTBs to `/boot/efi/`:
  - `bcm2712-rpi-5-b.dtb` and `bcm2712-d-rpi-5-b.dtb` (mainline naming);
  - `bcm2712d0-rpi-5-b.dtb` (Raspberry Pi downstream naming);
  - `bcm2712-rpi-500.dtb`;
  - `bcm2712-rpi-cm5-cm4io.dtb`, `bcm2712-rpi-cm5-cm5io.dtb`, `bcm2712-rpi-cm5l-cm4io.dtb`, `bcm2712-rpi-cm5l-cm5io.dtb`.

  `bcm283x-overlays` adds `overlays/bcm2712d0.dtbo`. — [Koji build 3151796 (file list via Koji API)](https://koji.fedoraproject.org/koji/buildinfo?buildID=3151796)
- The spec builds those DTBs from a tarball of Raspberry Pi kernel DTBs at `%define dtbver 6.18.65`. Changelog entries: "Update to 6.18.65 DT and overlay fixes" (2026-11-24) and "Update to 6.18.60 …" (2026-11-05). — [bcm283x-firmware.spec](https://src.fedoraproject.org/rpms/bcm283x-firmware/blob/rawhide/f/bcm283x-firmware.spec)
- Fedora `uboot-images-armv8` ships `/usr/share/uboot/rpi_arm64/u-boot.bin`, the file copied to the ESP as `rpi-u-boot.bin`. This is shown by the Fedora mdapi file list for f45 and by the FCOS docs. — [mdapi f45 file list: uboot-images-armv8](https://mdapi.fedoraproject.org/f45/files/uboot-images-armv8); [FCOS Pi 4 docs (`mv …/rpi_arm64/u-boot.bin …/boot/efi/rpi-u-boot.bin`)](https://docs.fedoraproject.org/en-US/fedora-coreos/provisioning-raspberry-pi4/)
- Fedora `uboot-tools-2026.10` (F45) carries three RPi patches: `Fix-NVMe-not-only-on-Raspberry-Pi-5.patch`, `raspberrypi-Add-quirk-for-RPi5-2Gb-rev-1.0.patch` and `rpi-copy-chosen-bootloader-partition-and-set-boot_partition.patch`. It also carries UEFI patches that load the FDT from disk (`uefi-distro-load-FDT-from-any-partition-on-boot-device.patch`, `uefi-initial-find_fdt_location-for-finding-the-DT-on-disk.patch`). — [uboot-tools.spec (f45)](https://src.fedoraproject.org/rpms/uboot-tools/blob/f45/f/uboot-tools.spec)
- Fedora `uboot-tools` changelog:
  - "Add initial bcm2712d0 identification" (2026-02-17)
  - "Enable NVME booting on RPi5" (2026-03-29, 2026.04-0.9.rc5)
  - "Fix detection of some revisions of RPi5" (2026-04-11)
  - "Update RPi PCIe patches" (2026-05-29)
  - "Fix for RPi5 serial console" (2025-04-20)
  - "Pass CMA FW setting through to kernel DT for Raspberry Pi" (2024-10)

  — [uboot-tools.spec (f45)](https://src.fedoraproject.org/rpms/uboot-tools/blob/f45/f/uboot-tools.spec)
- A user's F44 Pi 5 dmesg showed "EFI v2.11 provided by U-Boot". Another user (2026-04-30) identified `uboot-images-armv8-2026.04-2.fc44` and `/boot/efi/rpi-u-boot.bin` as the generic `rpi_arm64` build. — [Fedora Discussion thread, pages 1–2](https://discussion.fedoraproject.org/t/raspberry-pi-5-images-for-fedora-44/183204?page=2)
- A Fedora contributor described the design (2026-05-13): the Pi bootloader loads U-Boot to provide an EFI environment, then a normal EFI boot follows. Images are device-neutral. — [Fedora Discussion: Fedora installation on Raspberry Pi 5 to NVME](https://discussion.fedoraproject.org/t/fedora-installation-on-raspberry-pi-5-to-nvme/183747)

**(b) Upstream U-Boot**
- The U-Boot Raspberry Pi doc page lists `rpi_arm64_defconfig` targets for the 3B/3B+/4B/400/CM3/CM3+/CM4/Zero 2 W only, with no Pi 5 entry. It says "rpi_arm64_defconfig uses the device-tree provided by the firmware instead of the embedded one" (fetched 2026-12-06). — [docs.u-boot.org: Raspberry Pi](https://docs.u-boot.org/en/latest/board/broadcom/raspberrypi.html)
- D0 multi-FDT support, all in the v2026.04 rc cycle (U-Boot 2026.04 released early April 2026):
  - `board/raspberrypi: add multi-FDT support` (2026-03-12). — [e263f901](https://source.denx.de/u-boot/u-boot/-/commit/e263f901)
  - `board/raspberrypi: add bcm2712d0-rpi-5-b for Raspberry Pi 5` (2026-03-12). — [c15a7919](https://source.denx.de/u-boot/u-boot/-/commit/c15a7919)
  - `rpi: Update the naming for bcm2712 SoC RevD naming` (2026-03-26). — [4e64ea88](https://source.denx.de/u-boot/u-boot/-/commit/4e64ea88)
  - The original series said a v1.1 Pi 5 "can't boot Linux properly without additional changes specific to the d0 stepping". — [U-Boot list: board/raspberry: add FDT for bcm2712d0 (Feb 2026)](https://ratatoskr.run/u-boot/2026/02/10313469/t)
- **PCIe:** the "ARM: RPi5: Enable PCIe" series (v1 2026-02-27; v5 2026-06-01) "only enables the BCM2712 root complexes and allows for PCI enumeration". It landed on U-Boot master on 2026-06-04, between v2026.07-rc3 and -rc4, so it is in **v2026.07** (released 2026-07-06). Commits:
  - `pci: brcmstb: Support different variants using a cfg struct`. — [d0b2a1cb](https://source.denx.de/u-boot/u-boot/-/commit/d0b2a1cb)
  - `reset: Add RPi5 brcmstb reset facilities`. — [64ae1351](https://source.denx.de/u-boot/u-boot/-/commit/64ae1351)
  - `reset: Add RPi5 rescal reset facilities`. — [af4f915f](https://source.denx.de/u-boot/u-boot/-/commit/af4f915f)

  — [v1 cover letter](https://ratatoskr.run/u-boot/2026/02/10314416/t); [v5](https://ratatoskr.run/u-boot/2026/06/17071941/t)
- **NVMe:** `nvme: Fix missing address translation for PCIe inbound access` landed on U-Boot main on 2026-07-21, before v2026.10-rc1 (2026-07-27), so it is in v2026.10. — [09b1c0f9](https://source.denx.de/u-boot/u-boot/-/commit/09b1c0f9)
  - The v2 of that series ("Fix NVMe, not only on Raspberry Pi 5", 2026-07-06) also proposed enabling NVMe in the RPi 64-bit defconfig, with Peter Robinson's Tested-by. — [U-Boot list v2](https://ratatoskr.run/u-boot/2026/07/17220679/t)
  - `configs/rpi_arm64_defconfig` showed no such change on the source.denx.de mirror through 2026-08-13.
- U-Boot does not support RP1. openSUSE (2025-11-04) wrote that U-Boot lacked BCM2712 PCIe root-complex support and that USB sits behind RP1, so USB was unavailable in U-Boot **(possibly stale, >12 months; PCIe has since landed)**. — [openSUSE News: SUSE delivers Raspberry Pi 5 support](https://news.opensuse.org/2025/11/04/raspberrypi5-opensuse/)
- A third-party fork, `talos-rpi5/u-boot` release `v2026.10-rpi5-1` ("Enabling U-Boot for RPI CM5"), is "Das U-Boot version v2026.10, patched for Raspberry Pi 5 (BCM2712)" and claims "full USB support". It is not upstream. — [talos-rpi5/u-boot release](https://github.com/talos-rpi5/u-boot/releases/tag/v2026.10-rpi5-1)

**(c) UEFI (EDK2)**
- `worproject/rpi5-uefi` is archived ("This repository is no longer maintained and has been archived"; archived 2025-02-04 per search-index snippets).
  - README status: RP1 USB, PCIe, SD, HDMI, UART, GPIO (GIO/AON), RTC and RNG work.
  - **RP1 Ethernet, RP1 GPIO and RP1 PWM (fan) do not**, and neither does EEPROM-backed NVRAM.
  - ACPI is "under development"; the bundled DTB targets the RPi downstream 6.1.y kernel.
  - It was only tested on "early Raspberry Pi 5B models with the BCM2712C1 SoC".
  - It suggests edk2-rk3588 as "better supported hardware".

  — [github.com/worproject/rpi5-uefi](https://github.com/worproject/rpi5-uefi) **(possibly stale, >12 months)**
- A community fork (NumberOneGit/rpi5-uefi) published an "RPI5-D0v1" pre-release that remaps pinctrl for D0 boards (2GB/16GB/newer). It has a known framebuffer issue. — search-index summary of [FreeBSD wiki: Raspberry Pi 5](https://wiki.freebsd.org/arm/Raspberry%20Pi%205) and [GhostBSD-arm64 blog (Oct 2025)](https://ghostbsd-arm64.blogspot.com/2025/10/freebsd-143-booting-freebsd-on.html) (fork page not fetched; **UNVERIFIED** in detail)

### Inferences
- **(a) Firmware loading the kernel directly** is supported by Raspberry Pi firmware (`kernel=`, `initramfs`, `os_check`, DTB from the FAT partition). It would bypass EFI/GRUB/BLS, so Fedora's update tooling (kernel-install, bootupd, ostree/bootc deployments) would not manage which kernel boots. Fedora does not use it. I found no Fedora or bootc tooling that writes `kernel_2712.img`/`initramfs` for the Pi 5.
- **(b) U-Boot** is the only Fedora-integrated path. Pure upstream U-Boot v2026.10 has Pi 5 base support, D0 DT selection, PCIe and the NVMe offset fix. NVMe boot on Fedora 45 still depends on Fedora's extra `Fix-NVMe-not-only-on-Raspberry-Pi-5.patch` and possibly its config. USB-disk and network boot from U-Boot are not possible without RP1 support, which upstream U-Boot lacks.
- Which DT the kernel gets: Fedora's U-Boot patches load the FDT from disk, i.e. from the Fedora kernel's DTBs. Firmware DTBs (downstream RPi 6.18.65 DTBs in `bcm2712-firmware`) are the fallback and the HAT-overlay path. This matters for ostree/bootc layouts, where the kernel's DTBs live inside the deployment. It is an inference from patch names and the `config.txt` comment, not verified on hardware.
- **(c) UEFI/EDK2** is not viable for a Fedora server today: the project is archived, RP1 Ethernet is not working, and D0 boards need a fork.

### Gaps
- I did not confirm U-Boot 2026.10 final and 2027.01 contents for the RPi tree. The source.denx.de mirror stopped updating around 2026-08-13 (U-Boot appears to have moved infrastructure; its mailing list is now at lists.u-boot-project.org).
- I did not confirm whether `CONFIG_NVME`/PCI are enabled in upstream `rpi_arm64_defconfig` in 2026.10, versus only in Fedora's build.
- I did not read the exact contents of Fedora's three RPi U-Boot patches.
- I did not find the EEPROM firmware version or `BOOT_ORDER` required for NVMe boot with Fedora.

## Q4. Does a stock Fedora aarch64 image boot on a Pi 5 today? Concrete reports

### Takeaway
Yes, for the Pi 5 Model B with Fedora 44+ images. Reports from March to October 2026 show the stock F44 images booting from microSD with Ethernet, Wi-Fi and USB working. F44 needed a CMA kernel argument, and F45 does not. Early users hit random SD boot hangs, fan/thermal gaps and no NVMe. Per the maintainer, NVMe boot works by the F45 cycle. I found no Pi 5 reports specifically for Fedora IoT, Fedora CoreOS or fedora-bootc. The one bootc report linked by the maintainer could not be retrieved.

### Cited Findings
- **2025-09-08:** Robinson's "Initial Minimal Fedora Image for Raspberry Pi 5" used a Fedora kernel "with some enablement patches" (via COPR).
  - Worked: original rev C0 boards (4GB/8GB) with serial, SD, wired and wireless network, and USB (not for OS disks).
  - D0 boards ("2Gb/16Gb, newer 1.1 Rev 4/8Gb variants, the RPi500, CM5") crashed on boot.

  — [nullr0ute.com (2025-09-08)](https://nullr0ute.com/2025/09/initial-minimal-fedora-image-for-raspberry-pi-5/) **(possibly stale, >12 months)**
- **2026-03 to 2026-08**, user reports in the F44 images thread:
  - **2026-03-16:** Minimal image on a Rev 1.0 board booted. The first boot logged an `mmc0` timeout, and the fan ran constantly.
  - **2026-03-16:** KDE image showed random boot hangs and loss of HDMI after a reboot from the terminal, even with a second SD card.
  - **2026-03-25:** Rev 1.1 board on `6.19.9-300.pr1.fc44`, booted through U-Boot, fan inactive. A 512GB USB SSD (UAS) worked as a data disk.
  - **2026-03-30:** A user got fan control working only with an out-of-tree `pwm-rp1` port. The maintainer declined to carry it.
  - **2026-04-08:** a kernel panic on SD boot of the KDE spin.
  - **2026-04-30:** Bluetooth not working on F44.
  - **2026-08-02:** a user said "only Raspberry Pi OS runs on Pi 5", which contradicts the maintainer's reports.

  — [Fedora Discussion p.1](https://discussion.fedoraproject.org/t/raspberry-pi-5-images-for-fedora-44/183204); [p.2](https://discussion.fedoraproject.org/t/raspberry-pi-5-images-for-fedora-44/183204?page=2)
- **2026-03-20:** a Fedora contributor said "NVME is not working yet" for the F44 images. A separate user ran a Pi 5 NVMe server on an unofficial RPM Fusion-based image with a 6.12 kernel. — [Fedora Discussion: installation on Raspberry Pi 5 to NVME](https://discussion.fedoraproject.org/t/fedora-installation-on-raspberry-pi-5-to-nvme/183747)
- **2026-10-27:** the maintainer lists microSD and NVMe boot, wired and wireless networking, USB in Linux, basic thermal/fan and RTC as working on F45, and USB boot and sound as not working. The images named are Workstation (`Fedora-Workstation-Disk-45-1.2.aarch64.raw.xz`), written with `arm-image-installer --target=none`. Readers can use "your favourite flavour of Fedora" from the F45 RCs. — [nullr0ute.com (2026-10-27)](https://nullr0ute.com/2026/10/raspberry-pi-5-on-fedora/)
- **2026-03-15:** for `arm-image-installer`, the maintainer said to use `--target=none` because RPi targets are set up automatically. — [Fedora Discussion p.1](https://discussion.fedoraproject.org/t/raspberry-pi-5-images-for-fedora-44/183204)
- An undated 2026 secondary guide (written around the Fedora 45 beta, roughly September 2026, judging by search-index snippets) claims F44 "boots on the latest hardware, including the Raspberry Pi 5". This conflicts with the maintainer's F44 caveats; treat it as low quality. — [dotlinux.net guide](https://www.dotlinux.net/blog/install-fedora-raspberry-pi/)

### Inferences
- A **Fedora 45 Server or Minimal raw image** written with `arm-image-installer --target=none` is the closest "unmodified Fedora" path today. For IoT, CoreOS or bootc, the same three package sets must end up on the ESP:
  - `uboot-images-armv8`'s `rpi_arm64/u-boot.bin` as `rpi-u-boot.bin`;
  - `bcm283x-firmware` with `config.txt`;
  - `bcm2712-firmware` DTBs plus `bcm283x-overlays`.

  This follows the documented FCOS Pi 4 recipe. The Pi 5 variant of that recipe is untested in any source I found.
- Pick **microSD or NVMe** as the OS disk, not a USB SSD. U-Boot cannot read RP1 USB, so USB-attached root disks will not boot even though they work once Linux is up.

### Gaps
- No primary report of **Fedora IoT 45, Fedora CoreOS or fedora-bootc** booting on a Pi 5 was retrieved. The yaasharc.me bootc report link failed to load (**UNVERIFIED**).
- No report covers long uptime, unattended reboot cycles, or thermal throttling under container load on Fedora 45 + Pi 5.
- I could not verify whether the March 2026 SD hang reports were fixed in later kernels.

## Q5. Do hardware revisions (C1 vs D0, 2GB/16GB, Pi 500, CM5) matter?

### Takeaway
Yes. The D0 stepping uses different pin-controller compatibles and register offsets, so it needs its own DT (`bcm2712-d-rpi-5-b.dtb`, in mainline since 6.14). U-Boot needs revision detection to pick it (upstream in 2026.04, plus Fedora quirk patches for odd revisions such as "2Gb rev 1.0"). D0 parts include the 2GB, 16GB, newer rev 1.1 4/8GB, Pi 500 and CM5. With F44/F45, all Pi 5 **Model B** C1/D0 boards in 1/2/4/8/16GB are reported working. Pi 500/500+ and CM5 remain in progress: no mainline DTs exist, although Fedora ships downstream DTBs for them.

### Cited Findings
- A 2024 Raspberry Pi kernel patch series states that "most Pi5's released to date have used the C1 step of the SoC, whilst the 2GB Pi5 released in August is using the D0 step, as will other boards in future". — [drm/vc4 BCM2712 v2 cover letter (patchwork)](https://patchwork.kernel.org/project/linux-arm-kernel/cover/20241025-drm-vc4-2712-support-v2-0-35efa83c8fc0@raspberrypi.com) **(possibly stale, >12 months)**
- Mainline added the `Add DT for D-step version of BCM2712` commit in 6.14 ([44839e2ac8ec](https://github.com/torvalds/linux/commit/44839e2ac8ec)). The D0 DTS overrides the pinctrl compatibles to `brcm,bcm2712d0-pinctrl`/`brcm,bcm2712d0-aon-pinctrl` at new register addresses, and changes the uart10 interrupt. — [bcm2712-d-rpi-5-b.dts](https://github.com/torvalds/linux/blob/master/arch/arm64/boot/dts/broadcom/bcm2712-d-rpi-5-b.dts)
- In September 2025, Fedora's initial image crashed on boot on D0 boards. By March 2026, F44 images supported "revC and revD SoCs and 1, 2, 4, 8, or 16GB RAM". — [nullr0ute 2025-09-08](https://nullr0ute.com/2025/09/initial-minimal-fedora-image-for-raspberry-pi-5/); [nullr0ute 2026-03-14](https://nullr0ute.com/2026/03/fedora-44-on-the-raspberry-pi-5/)
- U-Boot selects the DTB by board revision (D0 multi-FDT, March 2026). Fedora additionally patches "Add quirk for RPi5 2Gb rev 1.0" and "Fix detection of some revisions of RPi5". — [U-Boot c15a7919](https://source.denx.de/u-boot/u-boot/-/commit/c15a7919); [uboot-tools.spec (f45)](https://src.fedoraproject.org/rpms/uboot-tools/blob/f45/f/uboot-tools.spec)
- A user built mainline 6.18.0 and found Ethernet/USB working on a rev 1.0 board but not a rev 1.1 board. — [RPi forums t=394796](https://forums.raspberrypi.com/viewtopic.php?t=394796) (date **UNVERIFIED**)
- Mainline has no Pi 500/500+ or CM5 board DTS. Fedora's `bcm2712-firmware` ships downstream `bcm2712-rpi-500.dtb` and four CM5 DTBs. The maintainer says "500/CM5 are still WIP". — [mainline dts/broadcom](https://github.com/torvalds/linux/tree/master/arch/arm64/boot/dts/broadcom); [Koji build 3151796](https://koji.fedoraproject.org/koji/buildinfo?buildID=3151796); [nullr0ute 2026-10-27](https://nullr0ute.com/2026/10/raspberry-pi-5-on-fedora/)
- The archived rpi5-uefi was only tested on C1. It notes that "Recent D0 models may require a newer EEPROM firmware", which can break UEFI graphics. — [worproject/rpi5-uefi](https://github.com/worproject/rpi5-uefi)
- Upstream U-Boot `configs: rpi: set NR_DRAM_BANKS to 8 to accommodate RAM on 16GB models` (2025-06-15), and `rpi: Fix DRAM size reporting to show total RAM` (2025-11-28). — [U-Boot 0cd85170](https://source.denx.de/u-boot/u-boot/-/commit/0cd85170); [5b702cf4](https://source.denx.de/u-boot/u-boot/-/commit/5b702cf4)

### Inferences
- For a Fedora 45 headless server, any Pi 5 **Model B** (1–16GB, C1 or D0) is fine. Avoid the Pi 500/500+ and CM5 for now. A 16GB board relies on the upstream U-Boot DRAM-bank fixes, which are in Fedora's 2026.x U-Boot.
- Keep the EEPROM bootloader current. D0 boards and UEFI attempts are sensitive to EEPROM firmware age, and the FCOS Pi 4 docs likewise recommend updating the EEPROM first.

### Gaps
- No authoritative Raspberry Pi document listing exactly which SKUs and board revisions use C1 versus D0 was fetched.
- No data on whether the Pi 500+ (with its NVMe slot) differs further from the Pi 500 for kernel support.
- No source confirms the 1GB Pi 5 model's stepping. It is listed by the maintainer as working.
