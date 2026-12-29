# multiclaw

Custom bootc images built from one repo with the
[Universal Blue image-template](https://github.com/ublue-os/image-template): two
[Bazzite](https://bazzite.gg) desktops and two headless Fedora servers.

| Image | Variant | Base image | Meant for |
|---|---|---|---|
| `portable-nvidia` | SwayFX desktop with the Noctalia shell. KDE Plasma stays as a fallback session. Adds the `nix` feature | `ghcr.io/ublue-os/bazzite-nvidia:stable` (NVIDIA LTS 580 driver) | Desktop/laptop with an older NVIDIA GPU (tested target: Dell Precision 5510, Quadro M1000M) |
| `htpc` | KDE Plasma Bigscreen TV interface, with Steam Gaming Mode one step away | `ghcr.io/ublue-os/bazzite-deck:stable` (AMD/Intel) | Living-room HTPC |
| `iot-pi` | Headless server (`server` variant) plus the `pi5` feature; **aarch64**, built on an arm runner | `quay.io/fedora/fedora-bootc:45` | Raspberry Pi 5 running podman/quadlet services |
| `iot-amd64` | Headless server (`server` variant) plus the `nuc` feature | `quay.io/fedora/fedora-bootc:45` | Intel NUC on bare metal, running podman/quadlet services |

The research behind the design is in [discovery-docs/bazzite-custom-images/](discovery-docs/bazzite-custom-images/)
and, for the Pi 5, [discovery-docs/raspberry-pi-5-bootc/](discovery-docs/raspberry-pi-5-bootc/).

## How it works

```
images.json ──► just build <image> ──► Containerfile (BASE_IMAGE, VARIANT, FEATURES build args)
                                          └─► build_files/build.sh
                                                ├─ copies system_files/shared/, system_files/<variant>/
                                                │  and system_files/features/<feature>/
                                                ├─ common.sh             (image identity + signing policy)
                                                ├─ variants/<variant>.sh  (desktop packages + session wiring)
                                                └─ features/<feature>.sh  (optional add-ons, e.g. nix)
```

- **`images.json` is the only place that pairs a base image with a variant and its features.** The
  GPU base (`bazzite`, `bazzite-nvidia`, `bazzite-deck`, `bazzite-deck-nvidia`, …) is independent
  of the variant's packages. Variant scripts never branch on GPU. They check that the base has what
  they need (for example, Bigscreen needs a deck base with `steamosctl`) and fail the build clearly
  if it doesn't.
- **Features** are optional add-ons listed in an entry's `"features"` array: `nix` for the
  desktops, and hardware support (`pi5`, `nuc`) for the servers.
- CI builds one job per `images.json` entry (see `.github/workflows/build.yml`), on the entry's
  `"runner"` if it has one (default `ubuntu-26.04`). An entry's `"arch"` (default `x86_64`) must
  match the host `just build` runs on.

### Adding an image

Add an entry to `images.json`. For example, Bigscreen on a newer NVIDIA card:

```json
{ "name": "htpc-nvidia", "base": "ghcr.io/ublue-os/bazzite-deck-nvidia:stable",
  "variant": "bigscreen", "description": "Bazzite HTPC with Plasma Bigscreen, NVIDIA open driver" }
```

**Put `nvidia` in the name of an image with an NVIDIA base.** Bazzite's own scripts look for it, for example to work around
a Steam crash. They also turn on handheld features if the name contains `deck`.

## Building locally

The build needs `podman`, `just` and `jq`. All three come preinstalled on Bazzite and other
Universal Blue images.

```bash
just build portable-nvidia
```
```bash
just build htpc
```

From inside a distrobox whose host lacks `jq`, there are two options:
- Run `just` in the container and forward only `podman` to the host:
  ```bash
  mkdir -p ~/.local/hostbin && ln -sf /usr/bin/distrobox-host-exec ~/.local/hostbin/podman
  ```
  ```bash
  PATH="$HOME/.local/hostbin:$PATH" just build htpc
  ```
- Or, on a NixOS host, run `nix-shell -p jq --run 'just build htpc'`.

## What each variant changes

**`portable-nvidia`** ([build_files/variants/swayfx.sh](build_files/variants/swayfx.sh)):
- **Packages:** one transaction installs:
  - SwayFX (from Terra) with Fedora's `sway-config-fedora` and `sway-systemd`. For now, its `sway` program
    is replaced by [our own build](build_files/patches/swayfx.sh) with two crash fixes from Sway, until
    SwayFX has them. `sway --version` then says `-patched`
  - **Noctalia** (Fedora), the shell: bar, launcher, notifications, lock screen, idle, wallpaper,
    on-screen display, clipboard, and network, Bluetooth and power controls
  - **Ghostty** (Terra) as the terminal
  - **Displays Settings** (nwg-displays, Terra) for resolution, scale, rotation and screen layout.
    KDE's display settings can't drive sway, so its menu entry only shows in SwayFX. It won't
    start without a `~/.config/sway` folder, so a per-user tmpfiles rule creates an empty one at
    login. sway still uses the image's config until you add your own there
  - fuzzel as a fallback launcher; neovim; grim and slurp; the wlr portal (screen sharing)
  - command-line tools: atool (archives), podman-compose and pv
  - fonts: Inter, Roboto, and the JetBrains Mono, FiraCode and Hack Nerd Fonts

  Terra is enabled for that transaction only and limited to the packages it supplies. Nothing
  duplicates what the KDE base or Noctalia already provides:
  - waybar, mako, rofi and the tray applets are left out (or not started), because Noctalia covers them.
  - KDE's own apps work in SwayFX too: Dolphin, Konsole, the Bluetooth and audio pages of System
    Settings, and the polkit password dialog. So there's no Nemo, blueman, pavucontrol or foot.
- **Default config ([system_files/swayfx/etc/sway/config](system_files/swayfx/etc/sway/config)):**
  - `exec noctalia`.
  - Vim-style bindings. `Mod+Space` opens the Noctalia launcher, `Mod+d` opens fuzzel,
    `Mod+Shift+Return` opens the terminal, and media and brightness keys go through Noctalia.
  - Tap-to-click with natural scrolling; Caps Lock as Escape, with Shift+Caps for Caps Lock.
  - Screenshots with grim and slurp, and swipe gestures to change workspace.

  It also starts KDE's polkit agent and pulls in Fedora's floating rules, XDG autostart and systemd
  session integration. It includes three files from `~/.config/sway/` when they exist: Noctalia's
  generated colours (`noctalia`), and the screen layout and workspace assignments that Displays
  Settings saves (`outputs`, `workspaces`).
- **Overriding:** add files to `~/.config/sway/config.d/`. A file with the same name as a vendor
  fragment replaces it, and an empty one turns it off, for example `80-swayfx.conf` (borders, gaps,
  corners, shadows, dim, animations) or `85-gaming.conf`. A full `~/.config/sway/config` replaces
  the whole default.
- **One look and one set of apps in both sessions:**
  - `QT_QPA_PLATFORMTHEME=kde` gives KDE apps under sway the same colours, icons, fonts and file
    dialogs as in Plasma.
  - The theme is Breeze. Change it once in KDE System Settings; that also sets the GTK theme.
  - Dolphin opens folders in both sessions.
  - Ghostty is SwayFX's terminal (`Mod+Shift+Return` and `xdg-terminal-exec`). Konsole stays KDE's
    terminal, and Dolphin's "Open Terminal" follows KDE's default-terminal setting.
  - Flatpak apps store secrets in KWallet. Fedora's sway portal config pointed at gnome-keyring,
    which isn't installed. Plasma Login Manager unlocks KWallet at login in every session.
- **New users** start with a Ghostty config in `/etc/skel` (FiraCode Nerd Font, 90% opacity).
- **Environment:** `SWAY_UNSUPPORTED_GPU=true` stops sway's NVIDIA warning. On this laptop the Intel
  iGPU drives every display, and the NVIDIA card only does render offload.
- **In a virtual machine only:**
  - `/etc/sway/environment` turns on wlroots' software cursor. QEMU's 3D-accelerated virtio-gpu
    otherwise shows the pointer upside down and offset
    ([QEMU issue 2315](https://gitlab.com/qemu-project/qemu/-/issues/2315)).
  - `sway-vm-autoresize.service` resizes the screen to follow the viewer window. The virtual GPU
    reports the new size, but wlroots ignores mode changes on a screen that stays connected.
  - Both check `systemd-detect-virt` and do nothing on real hardware.
- **Games on the NVIDIA GPU:** set a per-game Steam launch option of `switcherooctl launch %command%`.
  Don't set PRIME variables globally for Steam: its X11 update UI crashes under sway's Xwayland
  when they are set.
- **Login screen:** **SwayFX is the default session.** The image sets Plasma Login Manager's
  `[Greeter] PreselectedSession=sway.desktop` in `/usr/lib/plasmalogin/defaults.conf`. After a
  user's first login, the greeter remembers that user's last choice, so picking Plasma once keeps
  Plasma for them. KDE Plasma stays available as a fallback. To change the default, use *System
  Settings → Login Screen*, which writes `/etc/plasmalogin.conf`.
- **KWallet unlocks at login** in SwayFX too, as long as you log in with a password (autologin
  can't unlock it) and the wallet's password is your login password. In Plasma a systemd unit
  hands the login password over, but that unit is tied to the Plasma session. Its autostart
  entry is marked `X-systemd-skip`, which Fedora's sway session honours. So the sway config runs
  `/usr/libexec/pam_kwallet_init` itself.

**`htpc`** ([build_files/variants/bigscreen.sh](build_files/variants/bigscreen.sh)):
- **Packages:** installs `plasma-bigscreen` at exactly the base's Plasma version. The build fails if
  the versions differ.
- **Session wiring:** points Bazzite's deck "desktop mode" at Bigscreen in three places:
  steamos-manager's `platform.toml`, `os-session-select`, and `bazzite-autologin`.
- **Boot target:** ships `/etc/bazzite/desktop_autologin`, so a fresh install autologins into
  Bigscreen instead of Gaming Mode.
  - Change the default with `ujust`'s deck-session recipes, or
    `steamosctl set-default-login-mode game|desktop`.
  - Note: `bazzite-autologin` only writes `/etc/sddm.conf.d/zz-holo-autologin.conf` when it is
    missing. A machine *rebased* from stock `bazzite-deck` will likely keep booting to Gaming Mode
    until you switch the default login mode as above. This hasn't been tested yet.
- **Steam tile:** switches to Gaming Mode instead of opening the desktop Steam client. The
  OpenGamepadUI launcher is removed, because Bigscreen ignores hidden launchers.
- **Audio and browser:** HDMI/DisplayPort audio is preferred as the default output. Links open in
  Bazzite's Firefox Flatpak, because Aura isn't packaged for Fedora.

## Features

**`nix`** ([build_files/features/nix.sh](build_files/features/nix.sh)) adds the Nix package
manager in multi-user daemon mode, for user environments with home-manager, devenv and nix-direnv.
- Uses Fedora's own `nix` and `nix-daemon` packages. Flakes and `nix-command` are on, and members of
  `wheel` are trusted users, so they can use extra binary caches such as devenv's.
- **Build sandbox:** Fedora's Nix uses `/usr/bin/busybox` as the sandbox's `/bin/sh`, but only recommends
  the package, so the image installs `busybox` explicitly. Without it, prebuilt packages still work but
  local builds fail with `getting attributes of path "/usr/bin/busybox"`.
- **Not included:** the older commands (`nix-channel`, `nix-env`, `nix-shell`, `nix-build`, ...) are in
  Fedora's `nix-legacy` package. home-manager's activation script calls some of them, so add
  `nix-legacy` to the image before using home-manager.
- **Where the store lives:** `/` is read-only on bootc and Nix refuses a symlinked `/nix`, so the
  store lives in `/var/nix` and is bind-mounted onto `/nix` early in boot (`nix.mount`). It sits in
  `/var`, so image updates and rollbacks don't touch it.
- **SELinux labels:** Fedora's policy has no labels for `/nix`, and without them systemd can't create
  the daemon socket. The image adds file-context rules:
  - the store is labelled like `/usr`,
  - `/nix/var` like `/var`,
  - the socket directory like `/run`,
  - and `/var/nix` gets the same labels as `/nix`.

  tmpfiles fixes the top-level directories' labels on every boot. A store that was filled before
  these rules existed needs a one-off `sudo restorecon -R /var/nix`.
- **First run:** open a new login shell (the daemon profile scripts set `PATH`), then:
  ```bash
  nix run nixpkgs#hello
  ```
  ```bash
  nix run home-manager/release-26.05 -- init --switch
  ```
- **home-manager on a non-NixOS system:**
  - Set `targets.genericLinux.enable = true;`.
  - For Nix-installed fonts, set `fonts.fontconfig.enable = true;`.
  - Leave out what the image already ships (for example Noctalia and fish), so you don't end up
    with two copies.
  - Prefer Flatpak or image packages for GUI apps. Nix-built OpenGL/Vulkan apps can't find the
    system GPU drivers without extra setup (see home-manager's `targets.genericLinux.gpu`).
- **After system updates:** `/run/uupd-finished` is updated whenever Bazzite's updater (`uupd`) succeeds,
  automatically or through `ujust update`. A user's systemd path unit can watch it, for example to
  update home-manager afterwards.
- **Distrobox:** containers only see the store if they are created with `--volume /nix:/nix:ro`.

## Server images (Raspberry Pi 5, Intel NUC)

**`server` variant** ([build_files/variants/server.sh](build_files/variants/server.sh)) turns a plain
`fedora-bootc` base into a headless container host. Services run as podman quadlets (`/etc/containers/systemd/`),
deployed from elsewhere.
- **Updates:** `bootc-fetch-apply-updates.timer` checks for a new image once a night, between 19:30 and 20:00 UTC, and reboots
  only if there is one. CI only publishes when something changed, or once a week. A missed window waits for the next night.
  To give a server its own time, so that two never reboot together, create
  `/etc/systemd/system/bootc-fetch-apply-updates.timer.d/50-schedule.conf` on it. Image updates keep the file.
  ```ini
  [Timer]
  # The empty line clears the image's own time
  OnCalendar=
  OnCalendar=*-*-* 03:00:00 Europe/London
  RandomizedDelaySec=5min
  ```
- **Health checks:** greenboot rolls back a deployment that fails its checks. Fedora's network DNS check is disabled, because it
  reboot-loops a machine that boots without network. Add checks for your own services under `/etc/greenboot/check/required.d/`.
- **firewalld** is on, with Fedora's default zone. Open service ports with `firewall-cmd --permanent` on the machine.
- **Root growth:** the root partition grows into free space on first boot, on bare metal too.
- **Signing:** `common.sh` sets the container policy to reject by default, plus this repo's key for `ghcr.io/twelvefeets`.
  Other registries stay open so quadlets can pull, as on Bazzite.

**`pi5` feature** ([build_files/features/pi5.sh](build_files/features/pi5.sh)): the boot chain is Pi firmware → Fedora's
U-Boot → GRUB → bootc. Its pieces were tested by hand on a Pi 5 first
([notes/05](discovery-docs/raspberry-pi-5-bootc/notes/05-hardware-validation.md)).
- `pi5-dtb-sync.service` copies the kernel's device trees to the EFI partition at boot. Without it, U-Boot hands the kernel
  the firmware's device tree, which leaves out the RP1 chip: no Ethernet, USB or GPIO. The first boot after a kernel
  update still uses the previous kernel's device tree.
- `pi5-fan.service` controls the fan from the CPU temperature, because the upstream device tree has no fan node. If it stops,
  the fan runs at full speed.
- Pi firmware, U-Boot and Wi-Fi packages. The boot-partition files are staged in `/usr/lib/pi5-boot/` for building disk
  images later. bootc never updates a running Pi's boot partition.
- A serial console on the debug connector (`ttyAMA10`) via `kargs.d`.
- Tools for working on the Pi: `cec-ctl` (from `v4l-utils`), `lsusb`, `git` and `gh`. Add others here rather than with
  `rpm-ostree install`: bootc can't update a system that has layered packages.
- **Per device, not in the image:** the Wi-Fi connection, and a pinned Wi-Fi MAC. With the kernel's device tree, the Wi-Fi
  chip otherwise gets a random MAC on every boot. For example, in `/etc/NetworkManager/conf.d/`:
  ```ini
  [connection-pi5-wifi-mac]
  match-device=driver:brcmfmac
  wifi.cloned-mac-address=<the board's Wi-Fi MAC: Ethernet MAC + 1>
  ```

**`nuc` feature** ([build_files/features/nuc.sh](build_files/features/nuc.sh)) checks that the base has Intel
microcode and firmware. Add packages once `lspci -nn` on the NUC shows a need (e.g. Wi-Fi).
- **Serial console** on the internal header (`ttyS0`, 115200 8N1), alongside the screen: the GRUB menu, boot messages, a login
  prompt and the emergency shell. Turn the serial port on in the BIOS setup. From a laptop:
  ```bash
  picocom -b 115200 /dev/ttyUSB0
  ```
- The kernel arguments come from `kargs.d`, so image updates can change them. The GRUB part is written to
  `/boot/grub2/grub.cfg` once, by the installer. Image updates never change that file, so later changes to it are by hand.
- **Passwords:** a serial login needs a password, because SSH keys don't work there. You set them in the installer (below).

**Building:** `just build iot-amd64` works on an x86_64 host. `iot-pi` is aarch64, so `just build` refuses it on x86
and CI builds it on `ubuntu-26.04-arm` (the `runner` field in `images.json`).

**Install on the Pi** (from Fedora IoT 45, which already has a working boot partition):
1. Flash the [Fedora IoT 45 aarch64 raw image](https://dl.fedoraproject.org/pub/alt/iot/45/IoT/aarch64/images/), for example
   with `arm-image-installer --target=none --addkey=<your .pub>`. On first boot, copy the kernel's device tree to the EFI
   partition by hand for Ethernet (or use Wi-Fi), as in notes/05.
2. Switch, reboot, then switch again with signature checks on:
   ```bash
   sudo bootc switch ghcr.io/twelvefeets/multiclaw/iot-pi:latest
   ```
   ```bash
   sudo bootc switch --enforce-container-sigpolicy ghcr.io/twelvefeets/multiclaw/iot-pi:latest
   ```
3. Remove any hand-installed copies of the image's fixes, because units in `/etc` override the image's:
   `/etc/systemd/system/pi5-dtb-sync.service`, `/etc/systemd/system/pi5-fan.service`, `/usr/local/sbin/pi5-fan`,
   `/etc/firmware/`, and the `firmware_class.path=` kernel argument (`sudo rpm-ostree kargs --delete=...`). Check
   `rpm-ostree kargs` for `console=` arguments that are now listed twice.

**Install on the NUC** (replaces whatever is on it):
```bash
GITHUB_REPOSITORY_OWNER=twelvefeets just build-iso iot-amd64
```
Boot the ISO from USB and install. In the installer, set two passwords; they are stored on the NUC only, never in the image:
- **User Creation:** your user, as an administrator, with a password. This is the login for the serial console.
- **Root Account:** enable it and set a password. The emergency shell asks for this one when a boot fails. Leave SSH login with
  the root password off.

Then run the enforced `bootc switch` (step 2 above, with `iot-amd64`) after the first update.

## Testing in a VM (virt-manager)

bootc-image-builder turns a locally built image (from `just build <image>`) into a VM disk or an
installer ISO. It needs rootful, privileged podman, so these recipes copy your image into root's
podman storage and **ask for your sudo password**. Run them on the host, in a terminal, from this
folder, **without** a `sudo` prefix. They need only `just`, `podman` and `sudo`; `jq` isn't required.

```bash
just build-qcow2 htpc   # disk image → output/htpc/qcow2/disk.qcow2
```
```bash
just build-iso htpc     # installer → output/htpc/bootiso/install.iso
```

- **qcow2:** `build-qcow2` first asks for a **VM login username and password**. A
  bootc-image-builder disk has no user account, and Bazzite has no first-run wizard. The answers go
  into a temporary, owner-only, gitignored config that is deleted when the build finishes. Use a
  throwaway password; it only exists inside that VM. On `htpc`, this user becomes the
  autologin user.
- **ISO:** the installer asks for the user during installation.
- **Disk space:** each disk image takes roughly 10–15 GB, and copying an image into root's storage
  takes another ~12 GB. `just vm` uploads one more copy into libvirt's pool. Build one image at a
  time. Between them, run `just clean` and `sudo podman rmi localhost/<image>`.
- **One password prompt:** copying the image into root's storage, the build and the copy into
  `output/` all run under one `sudo`. Each of them can take longer than sudo's 5-minute
  password cache, so separate `sudo` calls would ask again partway through.
- **Interrupted builds** can leave `_build-bib.*` or `_build_podman_scp.*` folders holding
  root-owned files. Remove them with `sudo rm -rf _build-bib.* _build_podman_scp.*`.

**Create and start the VM** from the qcow2 (no sudo):
```bash
just vm portable-nvidia
```
- The recipe uploads the disk into libvirt's default storage pool (`/var/lib/libvirt/images`)
  through libvirt itself, and starts libvirt's `default` network if it's stopped.
- It then defines and boots `<image>-test` on `qemu:///system` with the settings below. That
  includes OpenGL on the first non-NVIDIA render node, with UEFI and Secure Boot off.
- Open virt-manager and double-click the VM to see its console.
- **To start over with a new disk:** remove the old VM with
  `virsh -c qemu:///system undefine <image>-test --nvram --remove-all-storage` (after a
  `virsh destroy` if it's running), then rebuild the qcow2 and run `just vm` again.

**virt-manager settings,** which `just vm` applies for you, or for setting up a VM by hand:
- **qcow2:** *New VM → Import existing disk image*, pointing at `disk.qcow2`.
- **ISO:** *Local install media*, with a new empty 60 GB disk.
- **Firmware:** UEFI (OVMF), without Secure Boot, because the image's kernel is signed with
  Universal Blue's key. Set this under *Customize configuration before install → Overview*.
- **CPU and RAM:** 4+ vCPUs and 8 GB RAM.
- **Video:** Virtio, with *3D acceleration* ticked.
- **Display:** Spice, with *Listen type: None* and *OpenGL* ticked.
- **Screen follows the window:** in the VM console window, tick *View → Scale Display → Auto resize
  VM with window*. This is a virt-manager setting, not part of the VM.

### What a VM can and can't show

| | Testable in a VM | Needs real hardware |
|---|---|---|
| `portable-nvidia` | SwayFX listed at login and starts. Noctalia's bar and launcher (`Mod+Space`); corners and shadows render; the pointer is the right way up, and the screen follows the window size; Displays Settings changes the resolution and keeps it after logging out and back in; Ghostty; Dolphin themed like in Plasma; a KDE password dialog (for example from `pkexec true`); portals; KDE fallback session (no second Bluetooth tray icon); `ujust`. Nix: `systemctl status nix.mount nix-daemon.socket`, then `nix run nixpkgs#hello`. Secrets: a Flatpak app that signs in should prompt for KWallet once | NVIDIA PRIME offload. The NVIDIA kernel modules won't load in a VM; that is expected. |
| `htpc` | Autologin into Bigscreen; navigation with keyboard (or a USB-passthrough controller); the Steam tile's behaviour | Steam Gaming Mode (gamescope is unreliable in VMs), HDMI audio, HDMI-CEC remotes |

- After an ISO install, check whether Bazzite's Flatpaks (the browser) were installed.
- Inside KVM guests, Fedora's `start-sway` sets `WLR_RENDERER=pixman` (wlroots' software renderer)
  and legacy KMS. SwayFX ignores the renderer setting and always draws with OpenGL, through virgl
  in the VM. Hence the software cursor above.

## Publishing and installing

**CI** ([.github/workflows/build.yml](.github/workflows/build.yml)) builds every `images.json` entry
in its own job.
- **When it runs:** on each push to `main`, every day at 12:24 UTC (GitHub often starts it 3 to 8 hours late, sometimes more than 12) to pick up base image updates, and on demand from
  *Actions → Build container image → Run workflow*. Pull requests are built but never published.
  Pushes and pull requests that only change documentation (READMEs, `discovery-docs/`, `live_iso/UPSTREAM.md`) are skipped.
- **Unchanged images aren't published.** CI compares each build's fingerprint (`just fingerprint`: package versions,
  the base's version, and this repo's files for that image) with the published image's. If they match, it stops there, so
  machines don't download and reboot for nothing. It still publishes when the published image is about a week old, isn't
  signed correctly, or the run was started by hand.
- **On `main`, each changed image is:**
  - rechunked for smaller updates with [chunkah](https://github.com/coreos/chunkah), after CI checks
    the chunkah image's signature. Unlike the template's rpm-ostree rechunker, chunkah keeps the
    image's labels (version, source commit, description), so `bootc status` shows the version;
  - pushed to `ghcr.io/twelvefeets/multiclaw/<image>` with the tags `latest`, `latest-<date>`, `<date>`, and
    variants with the commit SHA;
  - signed with cosign. The private key is the `SIGNING_SECRET` secret of the `publish`
    environment, which only the `main` branch can use, so pull requests and other branches build
    without it. The public key is [keys/cosign.pub](keys/cosign.pub).
- **Images built in CI trust that key for updates.** `common.sh` installs it with a
  `sigstoreSigned` policy for `ghcr.io/twelvefeets`. Local builds (vendor `localhost`) skip this.
- **After the first run:** open each package under the GitHub organisation's *Packages* tab. If its
  visibility is *Private*, change it to *Public* in *Package settings*, so machines can pull it
  without logging in.

**Check a published image's signature:**
```bash
cosign verify --key keys/cosign.pub ghcr.io/twelvefeets/multiclaw/portable-nvidia:latest
```

**Install on a machine** (not yet tested on hardware):
1. Install stock Bazzite with the matching base. For `portable-nvidia`, use the NVIDIA image
   for GTX 9xx/10xx-era cards (`bazzite-nvidia`). For `htpc`, use the HTPC/handheld
   image (`bazzite-deck`). **On the laptop this replaces NixOS: back up first.**
2. Switch to this image and reboot. Stock Bazzite doesn't know this repo's key yet, so this first
   switch can't check the signature:
   ```bash
   sudo bootc switch ghcr.io/twelvefeets/multiclaw/portable-nvidia:latest
   ```
3. Once booted into it, switch again with signature checks on. Every later update is then
   verified:
   ```bash
   sudo bootc switch --enforce-container-sigpolicy ghcr.io/twelvefeets/multiclaw/portable-nvidia:latest
   ```
4. `bootc status` should show the image. Updates then arrive through Bazzite's usual update
   service, or with `ujust update`.

**Alternatively, build an installer** that switches to the published image after installing:
```bash
GITHUB_REPOSITORY_OWNER=twelvefeets just build-iso portable-nvidia
```
Without that variable, `build-iso` makes a local test installer that stays on the image it was
built from. With it, run step 3 after the first update has installed the published image. For a
USB stick, the live installer below handles more for you.

### USB installer (live ISO)

`just build-live-iso` makes a bootable USB installer the way Bazzite makes its own ISOs: Bazzite's
installer recipe plus [Titanoboa](https://github.com/ublue-os/titanoboa). Both are git submodules
in [live_iso/](live_iso/UPSTREAM.md), pinned to exact commits; the recipe checks them out on first
use (about 140 MB). So far it's only been tried with `portable-nvidia`.

```bash
just build-live-iso portable-nvidia
```

- **No sudo:** it runs with your rootless podman. Run it on the host, from this folder.
- **Needs:** about 50 GB free, a network connection (about 10 GB of downloads: stock Bazzite, the
  published image and the Flatpaks), and an hour or more. It stops early if there isn't enough
  space.
- **Output** in `output/<image>/live-iso/`:
  - `<image>-live.iso`, probably over 10 GB, so use a 16 GB stick;
  - its `.sha256`;
  - `build-info.txt`, listing the image digests, this repo's commit and the Flatpak versions it used;
  - `build.log`.

  The ~25 GB build container (`<image>-live-root`) is deleted afterwards; `KEEP_LIVE_ROOT=1`
  keeps it.

**What's on the stick:**
- The live session is stock Bazzite's KDE desktop, not this image. It's for installing and
  troubleshooting, not for trying SwayFX.
- The installer is Anaconda. It installs `ghcr.io/twelvefeets/multiclaw/<image>:latest` from a copy on the
  stick, so installing needs no network.
- The build only accepts that copy if it's signed with [keys/cosign.pub](keys/cosign.pub).
- After installing, the system already checks signatures on updates, so the two `bootc switch`
  steps above aren't needed.
- Bazzite's KDE Flatpaks (Firefox, Okular, Gwenview, Flatseal, ProtonPlus and others) are on the
  stick and copied to the new system.
- The stick boots with Secure Boot on: the live session uses Fedora's signed kernel.
- The installer still says "Bazzite" in places.

**Write the stick** with Fedora Media Writer ("Select .iso file"), or with `dd`, replacing
`/dev/sdX` with the stick (`lsblk` shows it):
```bash
sudo dd if=output/portable-nvidia/live-iso/portable-nvidia-live.iso of=/dev/sdX bs=4M status=progress conv=fsync
```

**Install:**
1. Boot from the stick and pick *Install portable-nvidia*.
2. Install from the welcome dialog. After "Deployment starting" the installer shows no progress
   while it copies the system off the stick: about 20 minutes in a test VM, out of 26 for the
   whole install. It isn't stuck.
3. With Secure Boot on, the first reboot shows a blue MokManager screen. Choose *Enroll MOK* and
   enter the password `universalblue` to trust Universal Blue's kernel key.
4. `bootc status` should then show the signed `ghcr.io/twelvefeets/multiclaw/<image>:latest`.

**Reproducing a build:**
- `build-info.txt` records what went in.
- The upstream code and the Fedora image that builds the ISO are pinned.
- Stock Bazzite's `stable` tag, the published image's `latest` tag, Fedora packages and Flathub
  apps change over time. Rebuilding later gives a newer stick.

### One-time setup on the Dell Precision 5510

These steps are machine-specific, so they're done on the laptop rather than baked into the image.
Both persist across image updates.
- **Kernel arguments**, from the nixos-hardware profile for this model:
  - `i915.enable_psr=0` stops panel flicker.
  - `mem_sleep_default=deep` makes suspend use S3 sleep.
  - `acpi_rev_override=1` is the Dell ACPI workaround for this model.

  Reboot after running:
  ```bash
  sudo rpm-ostree kargs --append-if-missing=i915.enable_psr=0 --append-if-missing=mem_sleep_default=deep --append-if-missing=acpi_rev_override=1
  ```
- **Optional, log straight into SwayFX:** in `/etc/plasmalogin.conf`, under `[Autologin]`, set
  `User=<your user>` and `Session=sway.desktop`. Without a typed password, KWallet stays
  locked until something first asks for it.
- **Virtual machines:** run `ujust setup-virtualization`, which enables libvirtd, installs the
  virt-manager Flatpak and sets the needed kernel arguments.
