#!/bin/bash
# Intel NUC (x86_64) bare-metal server. fedora-bootc already ships what a wired NUC
# needs (CPU microcode, i915 and Realtek/Intel NIC firmware), so this only checks for it.
# Add packages here once `lspci -nn` on the NUC shows something missing (e.g. Wi-Fi:
# iwlwifi-mvm-firmware + NetworkManager-wifi).

set -xeuo pipefail

if [[ "$(uname -m)" != x86_64 ]]; then
	echo "The nuc feature needs an x86_64 build" >&2
	exit 1
fi

rpm -q microcode_ctl linux-firmware intel-gpu-firmware

# system_files/features/nuc/ adds a serial console: kernel arguments (kargs.d) and a GRUB
# drop-in, which only works while bootupd still builds grub.cfg from these files
test -f /usr/lib/bootupd/grub2-static/grub-static-pre.cfg
test -f /usr/lib/bootupd/grub2-static/configs.d/10_blscfg.cfg
