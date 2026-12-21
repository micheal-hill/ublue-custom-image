# Fedora "web installer UI" (Anaconda WebUI): what it is and whether it replaces Ventoy

Research date: 2026-12-21. Method note: from this network only raw.githubusercontent.com could be fetched. fedoraproject.org, fedoramagazine.org, docs.bazzite.gg, phoronix.com and ipxe.org did not resolve, and GitHub API access to the repos was refused. Claims from Fedora, Magazine and Phoronix pages are therefore based on **search-result summaries of those pages, not full-page reads**. Claims about Bazzite and titanoboa come from **primary source files read directly** from GitHub raw.

## 1. What is Anaconda WebUI, which Fedora releases/editions use it, and how is it launched?

### Takeaway
The "web installer" is Anaconda WebUI. It is Fedora's normal installer (Anaconda) with a new browser-based front end built on Cockpit and PatternFly. In a live ISO it runs locally: a Firefox window shows a Cockpit page served on localhost. It has been the default on Workstation since F42, on all Live spins since F43, and on Atomic installer ISOs in F45. A separate F45 change adds an opt-in **remote** mode, where you finish the install from a browser on another machine. Even in remote mode, the target machine still has to boot the installer media first.

### Cited Findings
- Anaconda WebUI became the default installer for Fedora Workstation in Fedora 42. It covered Live ISO installs only. — [Fedora Change: AnacondaWebUIforFedoraWorkstation](https://fedoraproject.org/wiki/Changes/AnacondaWebUIforFedoraWorkstation) (via search summary)
- F43 change: Anaconda WebUI became the default for Fedora Spins. Later material says it was "extended to all Live spins in Fedora Linux 43". — [Fedora Change: AnacondaWebUIforFedoraSpins](https://www.fedoraproject.org/wiki/Changes/AnacondaWebUIforFedoraSpins); [FESCo #3417](https://pagure.io/fesco/issue/3417); [Fedora Magazine: Web-based remote installation](https://fedoramagazine.org/web-based-remote-installation-for-fedora-linux-heres-what-were-building) (via search summary)
- F45 change "Anaconda WebUI Fedora Atomic": this switches the Silverblue, Kinoite, COSMIC Atomic, Sway Atomic and Budgie Atomic installer ISOs from the GTK Anaconda to the WebUI, with a fallback to GTK if problems are found. The F45 "What's new for Atomic Desktops" coverage says the Atomic installer ISOs **now use** the WebUI. I found no evidence that this happened in F44. — [Change page](https://fedoraproject.org/wiki/Changes/Anaconda_WebUI_Fedora_Atomic); [Fedora Magazine F45 Atomic](https://fedoramagazine.org/whats-new-for-fedora-atomic-desktops-in-fedora-linux-45/); [RHBZ 2517959](https://bugzilla.redhat.com/show_bug.cgi?id=2517959) (via search summary)
- Rollout plan: Workstation first, then the other editions, then Server last. — [Anaconda WebUI progress update and roadmap (Community Blog)](https://communityblog.fedoraproject.org/?p=14910) (via search summary)
- Architecture: the UI is built on Cockpit and PatternFly, with a Python/D-Bus Anaconda backend. In a live session, a `webui-desktop` launcher opens Firefox with a dedicated profile pointed at a localhost Cockpit URL (cockpit-ws on 127.0.0.1). The browser is set by the `webui_web_engine` config option, which is Firefox on Workstation. — [Fedora Magazine preview post](https://fedoramagazine.org/?p=41303&preview=true); [Anaconda docs: Customizing the Installer Web UI](https://anaconda-installer.readthedocs.io/en/latest/anaconda-webui/docs/customization.html); [Fedora Workstation issue #388](https://pagure.io/fedora-workstation/issue/388) (via search summary)
- Remote mode, F45 change "Web Based Remote Installation Support for Atomic Desktops" (a tech preview): boot the target with `inst.webui.remote`, and the installer serves its UI over HTTPS so it can be finished from a browser on another machine, using PIN authentication. Installs without this option are unaffected. A Phoronix article said FESCo approval was still pending when it was written. — [Change page](https://fedoraproject.org/wiki/Changes/Web_Based_Remote_Installation_Support_For_Atomic_Desktops); [Fedora Magazine](https://fedoramagazine.org/web-based-remote-installation-for-fedora-linux-heres-what-were-building); [Phoronix](https://www.phoronix.com/news/Fedora-45-Atomic-Remote-Install); [RHBZ 2517960](https://bugzilla.redhat.com/show_bug.cgi?id=2517960); [QA testcase Remote WebUI](https://fedoraproject.org/wiki/QA:Testcase_Anaconda_User_Interface_Remote_WebUI) (via search summary)
- Sources disagree on the auth boot option. The change page reportedly uses `inst.webui.remote.password=`. The QA testcase, a Discussion post and a third-party guide use `inst.webui.remote.pin=`, and the guide claims the shipped F45 installer ignores `.password=`. — [computingforgeeks guide](https://computingforgeeks.com/fedora-remote-install-webui/); [QA testcase](https://fedoraproject.org/wiki/QA:Testcase_Anaconda_User_Interface_Remote_WebUI) (via search summary; unverified, third-party for the "ignores" claim)

### Inferences
- When a forum mentions the "Fedora web installer UI", it almost certainly means this installer front end. It is not a way to create boot media or to boot a machine.
- Remote mode only moves the installer's *screen* to another machine's browser. The target must still boot Anaconda from somewhere (USB, ISO, or network boot), and a boot option has to be added at the boot menu.

### Gaps
- I could not read the full change pages, so I could not confirm FESCo approval of the remote-install change or its final shipped status in F45.
- I could not confirm whether remote mode works on Bazzite's own ISO. The change targets Fedora Atomic ISOs, and Bazzite ships its own build.

## 2. Does it affect how the ISO boots or how the USB is made? Does it change Ventoy compatibility?

### Takeaway
No. The WebUI starts only after the live system has fully booted, as an app inside the session. Booting still uses the classic Fedora live chain: GRUB2/shim, then kernel + initrd, then dracut `root=live:CDLABEL=<label> rd.live.image`, then `/LiveOS/squashfs.img`. Any Ventoy problem happens *before* the WebUI exists, so switching installer UI does not help or hurt Ventoy.

### Cited Findings
- Bazzite's live ISO boot entries (read directly): label `Bazzite-Live`, kernel line `/images/pxeboot/vmlinuz quiet rhgb root=live:CDLABEL=Bazzite-Live enforcing=0 rd.live.image`, initrd `/images/pxeboot/initrd.img`, plus a "Basic Graphics Mode" entry that adds `nomodeset`. — [ublue-os/bazzite installer/iso.yaml](https://raw.githubusercontent.com/ublue-os/bazzite/main/installer/iso.yaml)
- Titanoboa's ISO contract (read directly): the container image is converted to squashfs at `/LiveOS/squashfs.img`. The kernel and initrd go to `/images/pxeboot/`. Shim/GRUB2 EFI binaries come from `/boot/efi/EFI/$VENDOR`. The build uses mksquashfs, xorriso, implantisomd5 and grub2-mkimage. The layout is "inspired by the layout of Fedora bootc images and Fedora live ISO images". — [ublue-os/titanoboa main.sh](https://raw.githubusercontent.com/ublue-os/titanoboa/main/main.sh); [titanoboa README](https://raw.githubusercontent.com/ublue-os/titanoboa/main/README.md)
- Bazzite's official install guide lists Ventoy as a supported writing tool and notes that Ventoy needs extra steps for Secure Boot. — [Bazzite Installation Guide](https://docs.bazzite.gg/General/Installation_Guide/install-guide/) (via search summary)

### Inferences
- `root=live:CDLABEL=...` makes dracut look for a block device labelled `Bazzite-Live`. On a raw-written USB, that is the stick itself. Under Ventoy, it depends on Ventoy's device-mapper/ISO-hooking working for that initrd. Either way, this is the layer where a Ventoy boot failure would happen, and the installer UI plays no part in it.
- So the WebUI is **not** a Ventoy alternative. Writing the ISO raw to a USB (Fedora Media Writer, dd, balenaEtcher, Rufus in DD mode) is the right fallback, which is what the user is already doing.

### Gaps
- I could not read the Bazzite troubleshooting docs or Ventoy's compatibility list to name a specific Ventoy failure mode for titanoboa ISOs.

## 3. Does Bazzite / Universal Blue (titanoboa live ISOs) use Anaconda WebUI or another installer?

### Takeaway
The current Bazzite live ISO, built by titanoboa from `installer/`, installs `anaconda-live` and `firefox` and carries a code comment "Needed for Anaconda Web UI". In other words, it uses Anaconda with the WebUI, customised with Bazzite kickstart snippets. Earlier mentions of FyraLabs Readymade were a stated direction, not what ships today.

### Cited Findings
- Bazzite's "Build Live ISOs" workflow builds a payload container from `installer/` and then runs `ublue-os/titanoboa` (pinned commit) to produce `<image>-<tag>-live-amd64.iso`. NVIDIA variants use the non-NVIDIA desktop image as the live runtime, with the NVIDIA image as the install payload. — [bazzite build_iso.yml](https://raw.githubusercontent.com/ublue-os/bazzite/main/.github/workflows/build_iso.yml)
- The installer hook installs `firefox`, `anaconda-live`, libblockdev btrfs/lvm/dm and udisks2-btrfs, with the comment `mkdir -p /var/lib/rpm-state # Needed for Anaconda Web UI`. It appends Bazzite kickstart sections (BitLocker detection, Flatpak install, Secure Boot key enrollment prompt, and similar) to `/usr/share/anaconda/interactive-defaults.ks`. — [bazzite installer/titanoboa_hook_postrootfs.sh](https://raw.githubusercontent.com/ublue-os/bazzite/main/installer/titanoboa_hook_postrootfs.sh)
- Titanoboa says it hands off to "Anaconda or Readymade" for installation. A 2025 forum reply said Universal Blue was moving toward FyraLabs Readymade. A 2025 thread was titled "Bazzite doesn't have the new Anaconda web UI installer". — [nextain/titanoboa fork](https://github.com/nextain/titanoboa); [Universal Blue forum thread](https://universal-blue.discourse.group/t/bazzite-doesnt-have-the-new-anaconda-web-ui-installer/8290/3) (via search summary; older, 2025)
- Bazzite docs: the live ISO offers automatic partitioning only. A separate "legacy" ISO (the older Anaconda GTK installer) also exists. — [Bazzite Installation Guide](https://docs.bazzite.gg/General/Installation_Guide/install-guide/); [Legacy ISO guide](https://docs.bazzite.gg/uk/General/Installation_Guide/legacy-install/) (via search summary)

### Inferences
- The forum claims that Bazzite lacks the WebUI or is moving to Readymade look out of date. The current `main` branch source shows Anaconda WebUI (anaconda-live + Firefox).

### Gaps
- I could not run the ISO to confirm the WebUI rather than GTK is what actually appears. The evidence is the package list and code comments.
- I could not confirm whether a legacy (non-live) Bazzite ISO is still offered in December 2026.

## 4. Are there Fedora-official network/HTTP boot install options instead of a USB?

### Takeaway
Yes, but they need your own infrastructure. Fedora documents PXE and UEFI HTTP Boot installation servers (DHCP plus HTTP/TFTP serving `images/pxeboot/vmlinuz` and `initrd.img` with `inst.repo=`), and iPXE can boot the Fedora netinstall straight from a mirror. These boot the Fedora Everything/Server netinstall (Anaconda), not the Bazzite live ISO. For a single laptop, this is much more work than writing a USB.

### Cited Findings
- Fedora's install guide covers PXE and HTTP boot installation servers. HTTP boot is described as more reliable than PXE's TFTP. Many UEFI implementations, including the EDK2 firmware used by Fedora's virtualization stack, can boot directly from HTTP, and a firmware boot entry can point at an HTTP source. DHCP setup is similar to PXE (for example `vendor-class-identifier "HTTPClient"`). — [Fedora Install Guide: Setting Up an Installation Server (F36)](https://docs.fedoraproject.org/id/fedora/f36/install-guide/advanced/Network_based_Installations); [Fedora Server network-based installation](https://docs.stg.fedoraproject.org/id/fedora-server/installation/network-based) (via search summary; older release docs)
- iPXE's Fedora how-to boots `images/pxeboot/vmlinuz` and `initrd.img` from a Fedora mirror with `inst.repo=`. Secure Boot requires the Fedora UEFI shim. — [iPXE: Network-booting Fedora](https://www.ipxe.org/howto/fedora) (via search summary)
- RHEL 10 documents the same UEFI HTTP installation-source workflow. — [RHEL 10: Preparing a UEFI HTTP installation source](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/automatically_installing_rhel/preparing-a-uefi-http-installation-source) (via search summary)

### Inferences
- In principle you could netboot the Bazzite live ISO's kernel and initrd, since it has the same `/images/pxeboot` layout. But `root=live:CDLABEL=` expects a local labelled device, so you would need different arguments (for example `root=live:http://...`) and a server. I found no official Bazzite support for this.
- Another way to install Bazzite without a USB is to install any Fedora Atomic system and then `bootc switch` or rebase to the Bazzite image. That is outside this note's scope, and I did not research it here.

### Gaps
- I could not read the current (F44/F45) network-install docs. The versions I found cover F33 to F36, so paths and options may have changed.
- I found no Fedora "web/browser-based" installer that removes the need to boot install media on the target. Remote WebUI still requires booting Anaconda locally or over the network.
