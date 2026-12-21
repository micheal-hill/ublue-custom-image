# Ventoy vs Fedora 45-based live ISOs (Bazzite/titanoboa), and Ventoy security/trust concerns

Research date: 2026-12-21. Network note: discussion.fedoraproject.org pages were seen only as search snippets. docs.bazzite.gg, linux.kde.org, discuss.kde.org and thehackernews.com would not resolve from this session. GitHub issues and the search API were the main sources.

## How Ventoy boots dracut live ISOs and what changed in Fedora 45

### Takeaway
Ventoy's Linux boot path injects its own code into the distro's initramfs. That code used to write dracut hooks into the hard-coded path `/lib/dracut/hooks`. Fedora 45 moved the dracut hooks directory to `/var/lib/dracut/hooks`, so Ventoy's hooks never ran, and the live boot timed out in dracut's initqueue. Ventoy fixed this in 1.1.18 (09 Oct 2026). Some Secure Boot reports and one report about the final F45 release candidate continued afterwards.

### Cited Findings
- **The fix commit names the root cause.** Ventoy commit ca552e14c0 (2026-09-28) is titled "Change hard coded dracut hooks directory to variable. (#3753)". Its message reads: "Some distros (e.g. Fedora 45) change dracut hooks directory from /lib/dracut/hooks to /var/lib/dracut/hooks". — [Ventoy commit via GitHub search API, issue #3753](https://github.com/ventoy/Ventoy/issues/3753)
- **Upstream bug report.** Ventoy issue #3753, "Fedora 45 Beta can't boot", was opened 2026-09-16 against Ventoy 1.1.17 (UEFI, GPT), using Fedora-Workstation-Live-45_Beta-1.3. The symptom was `dracut-initqueue: timeout, still waiting for following initqueue hooks`. A commenter diagnosed that "dracut init hooks can't be copied from /dev/ventoy". Another user hit the same error with the Server ISO, and it booted when written with Fedora Media Writer. — [Ventoy #3753](https://github.com/ventoy/Ventoy/issues/3753)
- **Fix status.**
  - A CI build was offered on 2026-09-30.
  - Testers on 2026-10-01 and 2026-10-02 said the CI build boots, but not with Secure Boot.
  - The maintainer wrote "It should be fixed in 1.1.18" and closed the issue as completed/Fixed on 2026-10-09.
  - Reports after closing:
    - 2026-11-18: a user said upgrading from 1.1.17 to 1.1.18 fixed booting.
    - 2026-11-12 and 2026-11-18: another user said 1.1.18 still failed on Fedora 45 KDE with Secure Boot enabled, specifically on the final "1.4" compose, while 1.3 worked.
  - [Ventoy #3753](https://github.com/ventoy/Ventoy/issues/3753)
- **Release notes.**
  - Ventoy 1.1.18 (09 Oct) lists a "Fedora 45 beta boot issue" fix. It also changes the device-mapper name to a stable `/dev/mapper/VentoyPart`.
  - Ventoy 1.1.19 (04 Dec) fixes a grub2-mode regression introduced in 1.1.18, and fixes booting of NixOS 2605+ and the latest CoreOS.
  - 1.1.19 is the latest release seen.
  - [Ventoy releases](https://github.com/ventoy/Ventoy/releases)
- **Fedora forum report.** A Fedora 45 KDE live ISO would not boot from Ventoy. The kernel command line contained `root=live:/dev/ventoy`, and dracut logged "livenet: no url handler for /dev/ventoy". It worked when written directly to USB. A separate thread said "F45 live image does not work with it, something has changed from F44", and Fedora Media Writer worked. — [Fedora discussion 200693](https://discussion.fedoraproject.org/t/how-to-diagnose-fedora-45-kde-live-iso-not-bootable-from-ventoy/200693); [Fedora discussion 202176](https://discussion.fedoraproject.org/t/unable-to-boot-f45-workstation-beta-from-pendrive/202176) (search snippets only)
- **Fedora's live overlay.** Fedora live images use a device-mapper overlay named `live-rw`, for example `dmsetup status live-rw`. — [Fedora docs](https://docs.fedoraproject.org/cs/quick-docs/creating-and-using-a-live-installation-image/)
- **Separate open regression.** Ventoy issue #3811 (opened 2026-11-24, still open) reports a "Regression after 1.1.07: all Linux ISOs fail on internal NVMe (GPT) – 'not a regular file / you need to load the kernel first'". Only the title was read. — [Ventoy #3811](https://github.com/ventoy/Ventoy/issues/3811)

### Inferences
- The user's symptom, a hang waiting for `dev-mapper-live\x2drw.device`, fits the #3753 mechanism. dracut's dmsquash-live step normally creates `/dev/mapper/live-rw` from the root device. When Ventoy's injected hooks don't run, `/dev/ventoy` and its device-mapper mapping are never set up. Nothing then creates `live-rw`, and systemd waits until it times out. This is a strong match, but no source quotes this exact unit name for Ventoy.
- Any Fedora 45-based ISO, including Bazzite 45 titanoboa live ISOs, should hit the same hooks-path problem on Ventoy 1.1.17 or older. Upgrading the Ventoy USB to 1.1.18 or newer (1.1.19 preferred, since it fixes the 1.1.18 grub2-mode regression) is the first fix to try. With Secure Boot on, results are mixed even on 1.1.18.

### Gaps
- I could not confirm whether the late reports about the final F45 compose with Secure Boot are fixed in 1.1.19.
- No source explicitly ties Fedora 45's hooks-dir move to a specific dracut-ng version or changelog entry.
- I could not fetch the full Fedora discussion threads.

## Ventoy GitHub issues for Bazzite / Universal Blue, and workarounds

### Takeaway
Universal Blue live ISOs (titanoboa) had Ventoy "Normal mode" boot failures from 2025 onward. The long-standing workaround is Ventoy's "Boot in GRUB2 mode". In December 2026 a ublue member closed the titanoboa Ventoy issue, saying Ventoy had fixed it in a recent release. A user reported Ventoy 1.1.18/1.1.19 working for Bazzite.

### Cited Findings
- **bazzite #3068, "[live-iso] Ventoy: images not working".**
  - Opened 2025-08-15. Live ISOs showed "media not found" in Ventoy Normal mode.
  - Collaborator wolfyreload: "I get that exact error if I select the default of Boot in Normal Mode", and recommended GRUB2 mode.
  - Others confirmed GRUB2 mode works. One user (2026-01-21) said GRUB2 mode shut the machine down.
  - The issue was auto-closed as stale ("not planned") on 2026-11-14.
  - On 2026-12-17 a user wrote "this is a Ventoy problem, not a Bazzite problem", said 1.1.18 seems to fix it, and confirmed 1.1.19 works for installing Bazzite.
  - [ublue-os/bazzite #3068](https://github.com/ublue-os/bazzite/issues/3068)
- **titanoboa #97, "Ventoy Support".** Opened 2025-05-02 ("Bluefin live images do not boot when using Ventoy"). Member renner0e closed it on 2026-12-11, writing "ventoy has fixed this some time ago in some rather recent-ish release". No version was named. — [ublue-os/titanoboa #97](https://github.com/ublue-os/titanoboa/issues/97)
- **aurora #1300 (2025-11).**
  - A user said getaurora.dev states Aurora ISOs do not work with Ventoy, but that they work in GRUB2 mode, as Bazzite and Bluefin do.
  - The same user quoted Bazzite website HTML: "Your hardware has issues booting the installation media and requires Ventoy in GRUB2 mode to boot properly."
  - [ublue-os/aurora #1300](https://github.com/ublue-os/aurora/issues/1300)
- **Bazzite issues on the Ventoy tracker.**
  - Success reports, all from before Fedora 45: "bazzite-nvidia-open-stable-live-amd64.iso" #3609 (closed 2026-05-16), "Bazzite Live CD" #3367 (2025-09), and "Bazzite" #3333 (2025-08).
  - #3459 "Bazzite 41 - Init not found" (closed 2026-01).
  - #3176 "ventoy boot of bazzite results in kernel panic" (open, 2025-03).
  - [Ventoy issue search](https://github.com/ventoy/Ventoy/issues?q=bazzite)
- **Ventoy's general advice.** The Ventoy FAQ suggests that if nothing else works, disable Ventoy Secure Boot support and Secure Boot in the BIOS. — [Ventoy Official FAQ #3536](https://github.com/ventoy/Ventoy/issues/3536)

### Inferences
- There are two separate breakages that are easy to confuse:
  1. Older titanoboa live ISOs failing in Normal mode, worked around with GRUB2 mode.
  2. The Fedora 45 dracut hooks-path break, fixed in 1.1.18.
- For a Bazzite 45 NVIDIA live ISO, the practical order is:
  1. Update Ventoy to 1.1.19.
  2. Try Normal mode, then GRUB2 mode (press Ctrl+R or use the boot menu option).
  3. If Secure Boot is on, try with it off.
  4. Otherwise, dd the ISO directly to a USB drive, or use Fedora Media Writer.

### Gaps
- I did not find a Ventoy issue that targets Bazzite 45 specifically.
- I did not find a Bazzite-side confirmation that Bazzite 45 ISOs boot on Ventoy 1.1.19. The only report is one user comment on #3068.

## Universal Blue / Bazzite stance on Ventoy

### Takeaway
Bazzite's installation docs, as quoted in Feb 2026, say "Ventoy is not recommended under any circumstance and no support will be provided for it." A Universal Blue forum thread is titled "Dont use ventoy". Maintainers have also accepted Ventoy as a user-side choice, offering GRUB2-mode guidance. KDE Linux also declares Ventoy unsupported.

### Cited Findings
- **Bazzite docs wording.** Ventoy issue #3520 (2026-02-19, open, no replies) quotes the Bazzite install guide: "Ventoy is not recommended under any circumstance and no support will be provided for it." — [Ventoy #3520](https://github.com/ventoy/Ventoy/issues/3520), citing [Bazzite install guide](https://docs.bazzite.gg/General/Installation_Guide/Installing_Bazzite_for_Desktop_or_Laptop_Hardware/) (not directly fetchable here)
- **Universal Blue forum.** A thread titled "Dont use ventoy" exists; its snippet reads "Applications like Ventoy are known to have issues". — [universal-blue.discourse.group/t/dont-use-ventoy/483](https://universal-blue.discourse.group/t/dont-use-ventoy/483) (snippet only)
- **Maintainers declined a related request.** bazzite #4374 asked for NTFS support in GRUB so boot media could be made "without third party applications" (Rufus, Ventoy, Fedora Media Writer). It was closed as not planned on 2026-03-17. — [ublue-os/bazzite #4374](https://github.com/ublue-os/bazzite/issues/4374)
- **Anti-cheat check flags Ventoy's keys.** Bazzite 45's `ujust check-anticheat` (Easy Anti-Cheat Linux v2 readiness check) fails when Ventoy's MOKs are enrolled. Output: "[FAIL] Only well-known Machine Owner Keys / Not well-known: 'grub' 'Ventoy Secure Boot Root CA'". It advises removing them with mokutil. — [Ventoy #3792](https://github.com/ventoy/Ventoy/issues/3792) (opened 2026-11-04, open)
- **KDE Linux.** The KDE Linux Ventoy page says Ventoy is unsupported because "KDE Linux's image-based boot process is incompatible with Ventoy". A localized (Hebrew) copy adds that Ventoy "is designed to bypass Secure Boot using a reused Machine Owner Key", which conflicts with KDE Linux's code-integrity goals. — [linux.kde.org/docs/ventoy](https://linux.kde.org/docs/ventoy/); [Hebrew version](https://linux.kde.org/he/docs/ventoy/) (search snippets only; the English page's exact wording is unverified)

### Inferences
- "Unsupported" here means Bazzite won't triage boot failures that happen under Ventoy. It does not mean Ventoy can never work. For a user with an NVIDIA laptop who wants support, writing the ISO directly is the path Bazzite officially supports.

### Gaps
- I could not read the current Bazzite docs or the full ublue discourse thread, so I could not confirm whether the wording changed after Feb 2026.

## Ventoy security and trust concerns

### Takeaway
There are four documented concerns:
1. A large set of prebuilt binary blobs in the source tree, raised after the 2024 xz backdoor. Partly addressed by a blob list; there is no reproducible build.
2. A Secure Boot design that enrolls one shared Ventoy MOK on every machine. That key lets anything Ventoy chains to boot, and it now trips Bazzite's anti-cheat readiness check.
3. A single-maintainer, mostly unresponsive governance model.
4. The 2025 iVentoy incident, in which a closed-source binary shipped a self-signed root certificate and a test-signed kernel driver.

I found no Ventoy-specific CVE.

### Cited Findings
- **Blobs, issue #2795 (opened 2024-04-03).**
  - After the XZ-Utils backdoor, the reporter flagged prebuilt binaries in `cryptsetup`, `Unix/ventoy_unix` and `DMSETUP`: "There are more BLOBS than source code", and they "can contain everything and nothing".
  - The maintainer did not engage technically. On 2025-05-07 they closed it ("completed", then marked duplicate) in favour of #3224.
  - [Ventoy #2795](https://github.com/ventoy/Ventoy/issues/2795)
- **Blobs, issue #3224 (opened by the maintainer 2025-05-07, still open).**
  - The maintainer said "Ventoy is 100% open souce and everything is transparent".
  - The proposed plan is to build blobs via CI in separate repos, which "will definitely take a long time and need some help". The maintainer also said "reproducible build is perfect in theory, but it is very difficult in practice".
  - On 2025-05-14 the maintainer added `BLOB_List.md`.
  - There has been no visible maintainer follow-up since May 2025.
  - In October 2026 a third party (hnws) reported reproducing most binaries from source and listed discrepancies.
  - [Ventoy #3224](https://github.com/ventoy/Ventoy/issues/3224)
- **Kernel tainting.** An earlier issue (#2234, closed 2023-02-12) urged Ventoy to replace its "dm-patch" approach, which patches device-mapper behaviour in the booted kernel and taints it, with "a more secure and upstreamable solution". — [Ventoy #2234](https://github.com/ventoy/Ventoy/issues/2234) (title only)
- **Shared MOK.**
  - Ventoy's Secure Boot support works by enrolling a Ventoy key via MokManager on first boot. A GitHub comment notes that all Ventoy installations use the same MOK key, and that the key does not restrict what other binaries can be booted. — [Ventoy #2784](https://github.com/ventoy/Ventoy/issues/2784) (search snippet)
  - Since 1.1.14 (June 2026), Ventoy uses a new Secure Boot CA and shim (for the UEFI CA 2023 transition). Users must enroll the new key, so machines may carry both old and new Ventoy keys. — [Ventoy releases](https://github.com/ventoy/Ventoy/releases)
  - Issue #1001 (open since 2021) notes "ventoy mok key is labelled 'grub'". — [Ventoy #1001](https://github.com/ventoy/Ventoy/issues/1001)
- **Shim CVEs.**
  - I found no CVE assigned to Ventoy itself.
  - In 2026, ESET-reported old Microsoft-signed shims (CVE-2026-8863, CVE-2026-10797) were revoked via dbx in June Patch Tuesday. They allowed Secure Boot bypass because they skip SBAT checks. No source said Ventoy's shim is among them.
  - [SecurityWeek](https://www.securityweek.com/old-uefi-shims-expose-systems-to-secure-boot-bypass/amp/); [The Hacker News](https://thehackernews.com/2026/07/11-old-microsoft-signed-linux-uefi.html?m=0) (search snippets only)
- **iVentoy (May 2025).**
  - A May 6, 2025 Reddit/r/sysadmin post reported that iVentoy 1.0.20's `vtoypxe64.exe` (inside `iventoy.dat`) embedded and installed a self-signed root certificate, "JemmyLoveJenny EV Root CA0", along with a driver (`httpdisk_sig.sys`) signed with it.
  - Born City's headline called it "obscure certificates and drivers". The certificate name had appeared in earlier signature-abuse tools noted by Cisco Talos (2023).
  - The developer said the driver and certificate are only used inside the ephemeral WinPE RAM environment, which runs in test mode, and that the cert-loading code had been left in by mistake.
  - iVentoy 1.0.21 stopped installing the certificate.
  - Critics asked why it was undocumented and buried in a closed-source blob. Others saw "bad development practices, and naivety, rather than malice".
  - [Born City](https://borncity.com/win/2025/05/07/warning-iventoy-1-0-2-installs-obscure-certificates-and-drivers); [Ubunlog](https://en.ubunlog.com/iventoy-under-suspicion-for-replacing-drivers-and-certificates/); [r/sysadmin thread mirror](https://redlib.hbubli.cc/r/sysadmin/comments/1kghjf9/iventoy_tool_injects_malicious_certificate_and)
- **Governance.**
  - Issues, commits and releases are all handled by the single "ventoy" account (longpanda). It closed #2795 without a technical response, and has not replied in #3224 since May 2025.
  - The same maintainer did ship a targeted Fedora 45 fix within about 3 weeks.
  - [Ventoy #3224](https://github.com/ventoy/Ventoy/issues/3224); [Ventoy #3753](https://github.com/ventoy/Ventoy/issues/3753)
- **Packaging criticism.** A NixOS discussion argued against Ventoy because it ships "an embedded OS's worth" of prebuilt binaries not built from source. — [NixOS discourse](https://discourse.nixos.org/t/the-liveusb-is-peoples-first-impression/47464/5) (snippet)

### Inferences
- There is no evidence that Ventoy is malicious. The concerns are about verifiability and Secure Boot hygiene:
  - unaudited blobs
  - a globally shared MOK that persists in firmware after use
  - kernel/initramfs patching that distros can't support
- For a gaming install like Bazzite with EAC v2, the leftover Ventoy MOKs have a concrete downside, so users should remove them with mokutil after installing.
- The iVentoy episode is a separate product. It is still relevant to trust in the vendor's practices around closed binaries and certificates.

### Gaps
- No independent security audit of Ventoy was found.
- The full KDE Linux docs wording could not be verified because the host was blocked.
- I could not verify whether Ventoy's current shim (1.1.14+) carries SBAT entries, or whether it is affected by any 2026 dbx revocations.
- Some secondary sources label the iVentoy version as "1.0.2", but this most likely refers to 1.0.20.
