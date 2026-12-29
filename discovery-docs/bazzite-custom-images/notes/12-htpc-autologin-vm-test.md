# htpc automatic login in a VM (2026-12-28)

Tested PR #17 (34fa362, "Keep Bigscreen's automatic login across boots") on `bazzite-deck:stable` 45.20261228, in a UEFI q35 VM.
The comparison image is the same build with Bazzite's original line put back in `/usr/libexec/bazzite-hardware-setup`.

| Case | Result |
|---|---|
| Without the fix | 7 of 7 valid boots stop at the SDDM login screen, with no `zz-*-autologin.conf` left in `/etc/sddm.conf.d` |
| With the fix, new install | 4 of 4 boots log in to Bigscreen |
| With the fix, `/etc/bazzite/image_name` set to `bazzite-bigscreen` | Logs in (one of those 4 boots) |
| Without the fix, then `bootc switch` to the fixed image | 2 of 2 boots log in, with no manual repair |

One more boot without the fix isn't counted. It also stopped at the login screen, but hardware setup failed partway, because of the
`.pwd.lock` label below.

The service order was checked on 11 of the 14 boots, including the uncounted one, from `systemctl show` timestamps.
`bazzite-hardware-setup` ran last on all 11: `bazzite-autologin` writes the files about 4 to 6 seconds earlier, and SDDM starts right
after hardware setup. Nothing in the units orders the two services, but `After=rpm-ostreed.service tuned.service` holds hardware
setup back.

Not covered: real hardware, Gaming Mode and switching between the sessions, and a disk made by the ISO installer.

## Things learned

- Bazzite Portal (`yafti_gtk.py`) opens on top of Bigscreen at every login until "Launch at startup" is turned off in it.
- Running `useradd` in a chroot of the new deployment leaves `/etc/.pwd.lock` with the wrong SELinux label. `rpm-ostreed` and
  then `bazzite-hardware-setup` fail because of it. Run `setfiles` on that file too.
- After `bootc install to-disk`, which makes no `/boot` partition or `fstab`, systemd puts an automount on `/boot`. Staged updates
  then fail at shutdown with `Remounting /boot read-write: Invalid argument`, and the old image boots again. In the VM,
  `systemctl mask boot.automount` and a reboot fix it. The laptop, with its ext4 `/boot` partition, has no such automount.
- The method is the one in the NUC server VM test (`discovery-docs/raspberry-pi-5-bootc/notes/06-nuc-server-vm-test.md`). Installing took
  about half an hour with two installs at once, while the later `bootc switch` took a few minutes.
