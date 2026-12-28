#!/bin/bash
# Headless server layer for a plain Fedora bootc base (quay.io/fedora/fedora-bootc):
# containers run as podman quadlets, updates come nightly from this repo's signed
# image, and greenboot rolls back a deployment that fails its health checks.
# Hardware-specific bits are features (pi5, nuc), see images.json.

set -xeuo pipefail

# Needs a plain bootc base, not a desktop (Bazzite) one
if ! command -v bootc || [[ -d /usr/share/ublue-os ]] ||
	rpm -q --quiet plasma-workspace || rpm -q --quiet gnome-shell; then
	echo "The server variant needs a plain Fedora bootc base (e.g. quay.io/fedora/fedora-bootc)" >&2
	exit 1
fi

dnf5 -y install greenboot greenboot-default-health-checks firewalld

# greenboot's DNS check resolves Fedora's ostree repo, which this image never pulls from.
# Without network it fails every boot, reboots 3 times, then stops with "manual
# intervention required" (seen on a Pi 5 with Fedora IoT 45). Keep the local checks only.
conf=/etc/greenboot/greenboot.conf
test -f /usr/lib/greenboot/check/required.d/01_repository_dns_check.sh
grep -qx 'DISABLED_HEALTHCHECKS=()' "${conf}"
sed -i 's/^DISABLED_HEALTHCHECKS=()$/DISABLED_HEALTHCHECKS=("01_repository_dns_check.sh")/' "${conf}"
grep -qx 'DISABLED_HEALTHCHECKS=("01_repository_dns_check.sh")' "${conf}"

# The drop-ins in system_files/server/ only make sense if their units exist
systemctl cat bootc-fetch-apply-updates.timer bootc-generic-growpart.service >/dev/null
test -x /usr/bin/growpart

# greenboot-healthcheck also enables greenboot-set-rollback-trigger (Also=)
systemctl enable firewalld.service bootc-fetch-apply-updates.timer greenboot-healthcheck.service
