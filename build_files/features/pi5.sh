#!/bin/bash
# Raspberry Pi 5 (aarch64) hardware support on a Fedora bootc base. Tested by hand on a
# D0-stepping Pi 5 with Fedora IoT 45 first; see
# discovery-docs/raspberry-pi-5-bootc/notes/05-hardware-validation.md.
# Boot chain: Pi EEPROM -> config.txt -> Fedora's U-Boot (EFI) -> GRUB -> bootc entries.

set -xeuo pipefail

if [[ "$(uname -m)" != aarch64 ]]; then
	echo "The pi5 feature needs an aarch64 build (images.json \"arch\": \"aarch64\")" >&2
	exit 1
fi

# Pi firmware, Pi 5 device trees and overlays, U-Boot, and Wi-Fi (brcmfmac + NetworkManager).
dnf5 -y install bcm283x-firmware bcm2712-firmware bcm283x-overlays uboot-images-armv8 \
	brcmfmac-firmware NetworkManager-wifi

# Tools the Pi used as layered packages on Fedora IoT, which bootc can't update with: cec-ctl
# (v4l-utils) and lsusb (usbutils) for its hardware, git and gh for deploying from a checkout on it.
dnf5 -y install git gh usbutils v4l-utils

# These packages install the boot partition's files under /boot/efi, which bootc never
# deploys: the ESP of a running Pi keeps what it was flashed with. Stage them in /usr
# (with U-Boot under the name config.txt loads) for building disk images later, and
# leave /boot empty as bootc expects.
stage=/usr/lib/pi5-boot
mkdir -p "${stage}"
cp -a /boot/efi/. "${stage}/"
cp /usr/share/uboot/rpi_arm64/u-boot.bin "${stage}/rpi-u-boot.bin"
grep -qx 'kernel=rpi-u-boot.bin' "${stage}/config.txt"
test -f "${stage}/bcm2712-d-rpi-5-b.dtb"
rm -r /boot/efi

# With the kernel's DT, brcmfmac looks for the NVRAM named after its first compatible,
# "raspberrypi,5-model-b-d0" on D0 boards. Without it the Wi-Fi chip never starts.
# linux-firmware ships the link since late 2026; add it if this one doesn't.
nvram=/usr/lib/firmware/brcm/brcmfmac43455-sdio.raspberrypi,5-model-b
test -e "${nvram}.txt.xz"
[[ -e "${nvram}-d0.txt.xz" ]] || ln -s "${nvram##*/}.txt.xz" "${nvram}-d0.txt.xz"

# The kernel's own device trees must reach the ESP (pi5-dtb-sync), and the fan needs
# the userspace controller (pi5-fan): the upstream DT has no pwm-fan node.
test -d "/usr/lib/modules/$(ls /usr/lib/modules)/dtb/broadcom"
systemctl enable pi5-dtb-sync.service pi5-fan.service
