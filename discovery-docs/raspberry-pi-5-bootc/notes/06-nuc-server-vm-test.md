# nuc-server in a VM (2026-12-27)

Tested the commit "Add pi5-server and nuc-server headless images", with `fedora-bootc:45` (bootc 1.17.1, greenboot 0.16.7, kernel 7.3.11), in a UEFI q35 VM without
Secure Boot.

| Check | Result |
|---|---|
| Root grows on first boot | Pass. The disk was installed at 12 GB and enlarged to 40 GB before first boot: partition 3 went from 11.5 GB to 39.5 GB, and btrfs with it. On the second boot, growpart reports `NOCHANGE`. |
| greenboot with the network link down | Pass on two boots, the second with `boot_counter=3` set. It logs `health-check passed`, sets `boot_success=1` and clears the counter. No reboot loop; `systemctl is-system-running` says `running`; SELinux enforcing. |
| `bootc switch` to an unsigned tag | Refused, with and without `--enforce-container-sigpolicy`: `A signature was required, but no signature exists`. Nothing was staged. |
| Controls | A signed tag from the same owner passed the check and started downloading (stopped there). `podman pull` from quay.io still works. |

## Things learned

- `01_repository_dns_check.sh` skips itself when `/etc/ostree/remotes.d` is empty, as it is here, so in this image it passes
  offline even when run by hand. Disabling it is a safeguard; the reboot loop was seen on Fedora IoT, which has a remote.
- The *wanted* check `01_update_platforms_check.sh` fails on every boot for the same reason. It only logs a warning.

## Not covered

- The `just build-iso nuc-server` installer (needs sudo), and real NUC hardware.
- The unsigned image was one of this repo's cosign `.sig` tags, because every published image tag is signed.

## How, without sudo

bootc-image-builder needs root, so the disk was made with `bootc install to-disk` inside a temporary VM instead:

1. `podman save --format oci-archive` the image, and turn its root filesystem into an ext4 disk with `mkfs.ext4 -d`, in a
   rootless container of the image itself.
2. Boot that disk with the image's own `vmlinuz` and `initramfs.img` (`enforcing=0`, `systemd.run=<script>`,
   `systemd.mask=greenboot-healthcheck.service`). The script runs `bootc install to-disk --generic-image --filesystem btrfs
   --source-imgref oci-archive:... --target-imgref ghcr.io/micheal-hill/nuc-server:latest --enforce-container-sigpolicy
   --skip-fetch-check --root-ssh-authorized-keys ...` on an empty qcow2.
3. Boot the qcow2 with `virt-install` on `qemu:///session` and `link.state=down`, and use SSH over vsock (systemd sets it up),
   which works with networking off. `virsh domif-setlink ... up` brings the network back.

The host's `virsh` and `virt-install` are in the virt-manager Flatpak: `flatpak run --filesystem=<dir> --command=bash
org.virt_manager.virt-manager <script>`. Its libvirt daemons outlive a command by 2 minutes and keep the first command's file
access, so run everything from one Flatpak call.
