#!/bin/bash
# Temporary: builds SwayFX with Sway's fixes for two crashes that end the session, such as an
# app being killed while an input method's popup is open. Runs in its own build stage;
# variants/swayfx.sh replaces Terra's /usr/bin/sway with the result.
# Without anything in /out, the image keeps Terra's build. That happens by itself once
# SwayFX includes the fixes. Then this script, swayfx/, the Containerfile's stage and the part
# in variants/swayfx.sh can go.

set -xeuo pipefail

mkdir -p /out
if [[ "${VARIANT}" != "swayfx" ]]; then
	exit 0
fi

# The version that variants/swayfx.sh is about to install. It checks that it got the same.
fedora=$(rpm -E '%fedora')
version=$(dnf5 -q repoquery --repofrompath="terra,https://repos.fyralabs.com/terra${fedora}" --repo=terra \
	--arch="$(uname -m)" --latest-limit=1 --qf '%{version}\n' swayfx)
[[ "${version}" =~ ^[0-9.]+$ ]]

dnf5 -y install gzip patch tar
mkdir /tmp/swayfx
cd /tmp/swayfx
curl -fsSL --retry 3 "https://github.com/wlrfx/swayfx/archive/refs/tags/${version}.tar.gz" |
	tar -xz --strip-components=1

applied=0
for file in /ctx/patches/swayfx/*.patch; do
	if patch -p1 -F0 -f -R --dry-run <"${file}"; then
		echo "SwayFX ${version} already includes ${file##*/}"
	elif patch -p1 -F0 -f --dry-run <"${file}"; then
		patch -p1 -F0 -f <"${file}"
		applied=$((applied + 1))
	else
		echo "::warning::${file##*/} doesn't fit SwayFX ${version}: using Terra's build, maybe without the fix"
		exit 0
	fi
done
if ((applied == 0)); then
	echo "::notice::SwayFX ${version} includes all fixes: build_files/patches can be removed"
	exit 0
fi

dnf5 -y install gcc meson \
	'pkgconfig(cairo)' 'pkgconfig(gdk-pixbuf-2.0)' 'pkgconfig(glesv2)' 'pkgconfig(json-c)' \
	'pkgconfig(libdrm)' 'pkgconfig(libevdev)' 'pkgconfig(libinput)' 'pkgconfig(libpcre2-8)' \
	'pkgconfig(libsystemd)' 'pkgconfig(libudev)' 'pkgconfig(pango)' 'pkgconfig(pangocairo)' \
	'pkgconfig(pixman-1)' 'pkgconfig(scenefx-0.5)' 'pkgconfig(wayland-client)' \
	'pkgconfig(wayland-cursor)' 'pkgconfig(wayland-protocols)' 'pkgconfig(wayland-server)' \
	'pkgconfig(wlroots-0.20)' 'pkgconfig(xcb)' 'pkgconfig(xcb-icccm)' 'pkgconfig(xkbcommon)'

# `sway --version` tells the builds apart
sed -i "0,/version: '${version}'/s//version: '${version}-patched'/" meson.build
grep -q "version: '${version}-patched'" meson.build

# Fedora's main hardening flags
export CFLAGS="-O2 -g -fstack-protector-strong -fstack-clash-protection -fcf-protection -D_FORTIFY_SOURCE=3"
export LDFLAGS="-Wl,-z,relro,-z,now"
meson setup build --prefix=/usr --sysconfdir=/etc --buildtype=plain -Db_pie=true -Dwerror=false \
	-Dman-pages=disabled -Dswaybar=false -Dswaynag=false
meson compile -C build
install -m0755 -s build/sway/sway /out/sway
echo "${version}" >/out/version
echo "${fedora}" >/out/fedora
