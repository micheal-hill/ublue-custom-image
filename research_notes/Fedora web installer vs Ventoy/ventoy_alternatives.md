# Alternatives to Ventoy for booting Fedora 45 based live/installer ISOs (Bazzite / Universal Blue titanoboa)

Context: titanoboa ISOs are built with GRUB2 and shim (shimx64.efi, mmx64.efi) and a kernel cmdline like `root=live:CDLABEL=<label> rd.live.image` ([titanoboa README](https://raw.githubusercontent.com/ublue-os/titanoboa/main/README.md)). Because of that cmdline, whatever boots the ISO must make a block device carrying that CD label visible to the initramfs (dracut dmsquash-live). Ventoy does this with its own device-mapper hooks. Each alternative has to get there some other way.

Network limits during research: docs.bazzite.gg, docs.fedoraproject.org, discussion.fedoraproject.org, discuss.kde.org, linux.kde.org and groups.google.com were all unreachable (DNS blocked in this session). The GitHub API for ublue-os repos was also not enabled. Bazzite and Fedora doc content below therefore comes from search-result snippets, not full pages, and is marked as such.

## Single-ISO writers: which work, and which do Bazzite and Fedora recommend?

### Takeaway
Writing the ISO raw to the whole USB device is the supported path for this ISO type. Fedora Media Writer, `dd`, GNOME Disks "Restore Disk Image", or Rufus in DD mode all do this. Bazzite's docs list Fedora Media Writer first. Fedora forum staff recommend `dd` for command-line users and Fedora Media Writer for everyone else. Rufus in its default ISO mode, and Ventoy, are the methods with recurring failure reports.

### Cited Findings
- Bazzite's installation guide (search snippet; page unreachable) lists Fedora Media Writer as the recommended tool, with Rufus and Ventoy as alternatives. It notes that "Ventoy needs extra steps for Secure Boot Support to work" — [docs.bazzite.gg install guide (snippet via search)](https://docs.bazzite.gg/uk/General/Installation_Guide/install-guide/)
- An older Universal Blue forum thread is titled "Dont use ventoy" (unreachable, title only) — [universal-blue.discourse.group](https://universal-blue.discourse.group/t/dont-use-ventoy/483)
- Bazzite also requires Universal Blue's Secure Boot key to be enrolled: "otherwise keeping Secure Boot on in your BIOS will result in Bazzite not booting" (search snippet) — [docs.bazzite.gg](https://docs.bazzite.gg/General/Installation_Guide/install-guide/)
- Fedora forum guidance (snippet): "If you are skilled in the command line, use 'dd' to write the ISO. If not, use Fedora Media Writer." — [discussion.fedoraproject.org (via search)](https://discussion.fedoraproject.org/t/issues-installing-fedora-via-ventoy/201476)
- A Fedora 45 Beta user could not boot from a Ventoy stick. Re-writing the ISO with Fedora Media Writer let it boot (snippet) — [discussion.fedoraproject.org thread 202176](https://discussion.fedoraproject.org/t/unable-to-boot-f45-workstation-beta-from-pendrive/202176)
- A Bazzite user found that Fedora Media Writer aborted with a write error while Rufus worked (anecdotal) — [answeroverflow (Universal Blue Discord mirror)](https://www.answeroverflow.com/m/1303427178112880772)
- Rufus FAQ: Rufus defaults to "ISO mode" (it extracts files to FAT and rewrites the bootloader config) even for ISOHybrid images, and offers DD mode as an option. It argues DD mode confuses Windows users, prevents adding persistence or extra files, and leaves the backup GPT misplaced — [Rufus FAQ](https://github.com/pbatard/rufus/wiki/FAQ)
- Rufus 3.17+ uses Secure Boot signed UEFI:NTFS bootloaders, though some systems need the "3rd party UEFI CA" enabled — [Rufus FAQ](https://github.com/pbatard/rufus/wiki/FAQ)
- balenaEtcher: older versions (e.g. 1.4.4) contacted Google Analytics, Mixpanel and GoSquared, and users raised privacy complaints — [balena forums](https://forums.balena.io/t/serious-privacy-concerns-with-etcher-1-4-4/4103). User reports say a 2025 release removed analytics and set error reporting off by default (not confirmed from release notes) — [linux.org thread](https://www.linux.org/threads/are-you-using-balena-etcher.57031/page-2)
- Rufus update check: when the executable is named exactly `rufus.exe`, the update check is enabled without a prompt. Under any other name Rufus asks first. It can be turned off in settings — [Rufus FAQ](https://github.com/pbatard/rufus/wiki/FAQ)

### Inferences
- In ISO mode, Rufus copies files to a FAT32 partition. FAT32 cannot hold files over 4 GB, and Bazzite's squashfs is often larger than 8 GB. ISO mode then has to fall back to NTFS with UEFI:NTFS, and it rewrites the volume label and GRUB config, all of which can break `root=live:CDLABEL=`. DD mode avoids every one of these problems. For this ISO type, use DD mode.
- `dd`, GNOME Disks ("Restore Disk Image"), Fedora Media Writer, balenaEtcher and Rufus-DD all produce the same result: a byte-identical copy of the ISOHybrid image. The ISO's own signed shim and GRUB then boot natively. Differences come down to UX, verification and telemetry, not boot compatibility.
- The coordinator's plan to write the ISO directly to a second USB stick matches the supported method.

### Gaps
- Full text of Bazzite's current installation page and Fedora's "Creating and using a live installation image" quick-doc could not be fetched, so the exact recommended-tools list and any explicit "Ventoy unsupported" wording are unverified.
- Current balenaEtcher telemetry behaviour is not confirmed from official release notes.

## Multi-ISO alternatives: GRUB2 loopback with iso-scan, Easy2Boot, YUMI, MultiBootUSB, glim, Ventoy forks

### Takeaway
The most promising non-Ventoy multi-ISO route for this ISO type is a hand-written GRUB2 `loopback` entry that passes `iso-scan/filename=`. Upstream dracut-ng's dmsquash-live still ships iso-scan, and it loop-attaches the ISO so the CDLABEL device appears. It has caveats: the ISO is over 4 GB (so not FAT32), the initramfs needs a driver for the stick's filesystem, and Fedora has historically called loop booting unsupported. Glim, Easy2Boot and YUMI are GRUB/grub4dos wrappers around the same idea, and none is documented as supporting Bazzite or Fedora 45.

### Cited Findings
- dracut-ng `parse-iso-scan.sh` reads `iso-scan/filename` with `getarg`. If set, it queues `/sbin/iso-scan "$isofile"` with `initqueue --settled --unique` — [dracut-ng parse-iso-scan.sh](https://raw.githubusercontent.com/dracut-ng/dracut-ng/main/modules.d/70dmsquash-live/parse-iso-scan.sh)
- dracut-ng `iso-scan.sh` walks `/dev/disk/by-uuid/*`. It mounts each filesystem read-only and checks whether the given path exists. On a match it runs `losetup -f` on the ISO, triggers udev `add`, symlinks `/run/initramfs/isoscandev` to the host partition, and leaves the host mounted at `/run/initramfs/isoscan`. Only filesystems the initramfs can mount, and that have a UUID, are scanned. The first match wins — [dracut-ng iso-scan.sh](https://raw.githubusercontent.com/dracut-ng/dracut-ng/main/modules.d/70dmsquash-live/iso-scan.sh)
- Historical Fedora position: Red Hat bug "iso-scan/filename boot option not supported in Fedora?" (closed ERRATA). There are also bugs about F14/F15 live ISOs failing from GRUB2 with iso-scan — [RHBZ 557426](https://bugzilla.redhat.com/show_bug.cgi?id=557426), [RHBZ 650672](https://bugzilla.redhat.com/show_bug.cgi?id=650672), [RHBZ 723801](https://bugzilla.redhat.com/show_bug.cgi?id=723801)
- Community reports of working Fedora 34 and 36 GRUB entries using `iso-scan/filename=$isofile root=live:CDLABEL=... rd.live.image` (snippets) — [Fedora discussion F34](https://discussion.fedoraproject.org/t/booting-several-isos-with-grub2-on-fedora-34/67259), [Fedora users list 2022](https://lists.fedoraproject.org/archives/list/users@lists.fedoraproject.org/message/4KOYMT4AQPLSDX3HMQKJ4747ZXQDDPYI)
- Fedora's GRUB (F33–F37) was reported to throw out-of-memory errors on `loopback` (snippet) — [Fedora discussion](https://discussion.fedoraproject.org/t/grub-shipped-within-fedora-since-33-to-36-some-features-are-unavailable-or-broken/78096). A Fedora proposal asks for better `loopback.cfg` support — [Fedora discussion 143928](https://discussion.fedoraproject.org/t/grub-better-support-for-booting-iso-from-loopback-via-loopback-cfg/143928)
- glim: a set of GRUB configs for a FAT32 stick labelled `GLIM`, with a `fedora` directory. It says "ISO images greater than 4GB won't be supported" on FAT32, notes Fedora supports exFAT but not NTFS, does not mention Secure Boot, and its copyright reads 2012–2023 — [glim README](https://raw.githubusercontent.com/thias/glim/master/README.md)
- Easy2Boot: its Fedora pages cover Fedora 33/36 with persistence. Its agFM page says some firmware won't load the shim it uses for Secure Boot (in that case it advises disabling Secure Boot), and some boot modes need contiguous ISO files — [Easy2Boot Fedora](https://easy2boot.xyz/fedora-33-with-persistence/), [Easy2Boot agFM](https://easy2boot.xyz/agfm/)
- YUMI has an exFAT edition for large ISOs. Nothing found on Fedora 45 or Bazzite specifically — [YUMI exFAT](https://yumiusb.com/yumi-exfat/)
- Ventoy concerns: issue #2795 "Remove BLOBs from the source tree" (opened 2024-04-03, after the xz backdoor) was about prebuilt cryptsetup, dmsetup and ventoy_unix binaries. The maintainer did not answer the technical questions and closed it on 2025-05-07 as a duplicate of #3224 — [Ventoy #2795](https://github.com/ventoy/Ventoy/issues/2795). A `BLOB_List.md` with origins and SHA256 hashes was later added (per forum summaries; not verified directly) — [CachyOS forum](https://discuss.cachyos.org/t/the-ventoy-situation/8321)
- KDE Linux's docs state Ventoy is not supported for KDE Linux images (a different distro; title and snippet only) — [discuss.kde.org](https://discuss.kde.org/t/kde-linux-does-not-support-ventoy/49261)

### Inferences
- Mechanically, iso-scan should work with titanoboa ISOs. Once the ISO is loop-attached, udev creates `/dev/disk/by-label/<CDLABEL>` for the loop device, which is exactly what `root=live:CDLABEL=` waits for. This only holds if the ISO's initramfs includes the dmsquash-live iso-scan pieces (normal for Fedora live initramfs) and a driver for the stick's filesystem. ext4 or vfat are safe. Whether exFAT or NTFS work depends on the image's initramfs and is unverified.
- Because Bazzite ISOs exceed 4 GB, a FAT32-only tool (default glim) cannot hold them. An ext4 or exFAT data partition is needed, plus a small FAT ESP holding a Secure Boot signed shim and GRUB (e.g. Fedora's) that can read that filesystem.
- A practical "manual Ventoy" layout: ESP with Fedora shim+grubx64, an ext4 partition holding the ISOs, and one menuentry per ISO along the lines of `loopback loop /bazzite.iso; linux (loop)/images/pxeboot/vmlinuz root=live:CDLABEL=<label> rd.live.image iso-scan/filename=/bazzite.iso; initrd (loop)/images/pxeboot/initrd.img`. Under Secure Boot, Fedora's signed GRUB will verify the ISO's kernel through shim, provided the kernel is signed by a key shim trusts. Bazzite kernels need the ublue MOK enrolled.
- Easy2Boot and YUMI are viable only with testing. Neither documents Fedora 45 or Bazzite. Easy2Boot contains closed or third-party grub4dos/agFM components and a custom shim path, and I found no primary source stating which parts are closed.
- Ventoy forks: I found no maintained, widely adopted fork in search results.

### Gaps
- No source confirms iso-scan working specifically with a Fedora 43+ or titanoboa ISO. It needs a real test.
- No source found on MultiBootUSB (the Python project) being maintained, or supporting Fedora 4x.
- No primary source on which Easy2Boot components are closed-source.

## Network boot: netboot.xyz, UEFI HTTP boot, iVentoy, PXE

### Takeaway
netboot.xyz has no documented Bazzite or Universal Blue entry. Its Fedora entries are standard Fedora netinstall/live. iVentoy can PXE-boot arbitrary ISOs but is closed source and had a 2025 certificate/driver controversy. Generic PXE or UEFI HTTP boot of a titanoboa ISO is possible in principle (the kernel and initrd sit at `/images/pxeboot/`) but would need `root=live:http://...`-style squashfs fetching, which is undocumented for these images.

### Cited Findings
- netboot.xyz is an iPXE menu that boots OS installers and tools from BIOS/UEFI with EFI, legacy, ISO and USB bootloaders available. Bazzite does not appear in its menu per the repo and docs — [netboot.xyz GitHub](https://github.com/netbootxyz/netboot.xyz), [netboot.xyz docs](https://netboot.xyz/docs/)
- titanoboa places the kernel and initrd at `/images/pxeboot/vmlinuz` and `/images/pxeboot/initrd.img` — [titanoboa README](https://raw.githubusercontent.com/ublue-os/titanoboa/main/README.md)
- iVentoy (ventoy/PXE#106, May 2025): version 1.0.2's Windows path installed a self-signed root cert "JemmyLoveJenny EV Root CA0" and an httpdisk driver. The developer said it was needed because WinPE boots in test mode and that it would be removed. A secondary report says it was dropped in 1.0.21 — [BornCity](https://borncity.com/win/2025/05/07/warning-iventoy-1-0-2-installs-obscure-certificates-and-drivers), [Ubunlog](https://en.ubunlog.com/iventoy-under-suspicion-for-replacing-drivers-and-certificates/), [ventoy/pxe repo](https://github.com/ventoy/pxe)

### Inferences
- The iVentoy certificate issue affected the Windows install path, not Linux ISOs. Even so, iVentoy comes from the same maintainer as the Ventoy blob debate and is partly closed source.
- Any PXE route needs a DHCP/TFTP/HTTP server and, for Secure Boot, a signed shim and GRUB chain. That is heavier than a USB stick for a single laptop.

### Gaps
- No source found testing netboot.xyz or a plain PXE setup with a Bazzite or titanoboa image, or confirming `root=live:http://` support in these initramfs builds.

## Hardware ISO emulators and USB-gadget CD-ROM emulation

### Takeaway
Hardware or gadget CD-ROM emulators present the ISO as a real optical drive, which suits `root=live:CDLABEL=` well: the label is on the emulated CD and no initramfs tricks are needed. Secure Boot then behaves exactly as with a raw-written stick. The kernel's own mass-storage gadget (`cdrom=1`) and devices like IODD/Zalman support this. Reported caveats are file-size limits and filesystem quirks.

### Cited Findings
- Linux Mass Storage Gadget: per-LUN `cdrom` option (forces read-only, 2048-byte blocks), backing file swappable through sysfs, up to 8 LUNs — [kernel.org mass-storage docs](https://docs.kernel.org/usb/mass-storage.html)
- An open-source "gadget_cdrom" project uses buttons to select an ISO to present as a CD-ROM (Banana Pi M2 Zero) — [gadget_cdrom_bpi_m2_zero](https://github.com/rzrbld/gadget_cdrom_bpi_m2_zero)
- A USB Armory mailing-list thread is titled "Remove 2.18GB ISO limit on usb_f_mass_storage module" (unreachable; title only, which suggests a historical size cap in CD-ROM mode that matters for over-8 GB ISOs) — [groups.google.com usbarmory](https://groups.google.com/g/usbarmory/c/pm9QBj2R-0I)
- Zalman and IODD caddies: ISOs placed in `\_ISO` appear as a virtual CD/DVD. One GitHub issue reports a Zalman VE-200 failing to read `_ISO` on exFAT created by fuse-exfat — [RMPrepUSB Zalman](https://rmprepusb.com/?p=1507), [relan/exfat#4](https://github.com/relan/exfat/issues/4)
- An Easy2Boot-affiliated page claims IODD can Secure Boot hundreds of ISOs (vendor-leaning, unverified) — [easy2boot.xyz agFM](https://easy2boot.xyz/agfm/)

### Inferences
- For a multi-ISO setup that avoids bootloader shims entirely, emulated CD-ROM is the cleanest fit. Before relying on it, check that the device or kernel supports ISOs over 4 GB (DVD-DL size) in CD mode.
- DriveDroid (Android) works on the same principle, but I found no current source on its maintenance or Android-version support.

### Gaps
- No primary source confirms current IODD or Zalman models' maximum ISO size, or Secure Boot behaviour with 8 GB+ ISOs.
- The current state of the f_mass_storage CD-ROM size limit (whether and when it was lifted) is unverified.
- No current source found on DriveDroid or isostick maintenance.
