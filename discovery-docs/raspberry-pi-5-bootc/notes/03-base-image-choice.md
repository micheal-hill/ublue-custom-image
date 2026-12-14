# Base image choice for a headless aarch64 (Raspberry Pi 5) bootc home server: Fedora IoT vs Fedora CoreOS vs fedora-bootc vs uCore (CentOS Stream bootc as fallback)

Research date: 2026-12-06 (Fedora 45 is the current release; Fedora 46 is Rawhide).

How the data was gathered:

- Registry facts (tags, architectures, labels, sizes) come from anonymous, read-only registry API calls made on 2026-12-06: `https://quay.io/api/v1/repository/<repo>/tag/`, `https://quay.io/v2/<repo>/manifests/<tag>`, and `https://ghcr.io/v2/ublue-os/<image>/manifests/<tag>`.
- "Size" means the sum of the compressed layer sizes in the `linux/arm64` manifest. It is not the installed size.
- `docs.fedoraproject.org` returned an Anubis bot-protection page to automated fetches. Fedora documentation was therefore read from its sources:
  - The Fedora CoreOS AsciiDoc sources (github.com/coreos/fedora-coreos-docs).
  - The Fedora bootc AsciiDoc sources (gitlab.com/fedora/bootc/docs).
  - The Fedora IoT docs' English translation templates (`.pot`), from forge.fedoraproject.org/localization-docs/iot.
- The rendered page URLs on docs.fedoraproject.org are given where useful. They may need a browser to open.

## 1. Published image references, aarch64 availability, streams/tags, cadence, and intent to derive

### Takeaway

All four Fedora-family candidates publish multi-arch images that include `linux/arm64`. Every one carries the `containers.bootc=1` label, so any of them works in a `FROM` line for an aarch64 build:

- `quay.io/fedora/fedora-coreos:stable`
- `quay.io/fedora/fedora-iot:45`
- `quay.io/fedora/fedora-bootc:45`
- `ghcr.io/ublue-os/ucore{-minimal,,-hci}:stable`

`quay.io/centos-bootc/centos-bootc:stream10` also publishes arm64.

Only fedora-bootc and uCore are positioned by their maintainers as images to derive from with a Containerfile. Fedora CoreOS steers heavy customisation to fedora-bootc.

Fedora IoT is now published as its own bootc container (`quay.io/fedora/fedora-iot`). It comes out of the same compose as fedora-bootc, but it is built on the `minimal-plus` tier plus IoT packages, not on the `standard` tier.

Bottom line, an inference argued in the sections below:
- **Default pick: `FROM quay.io/fedora/fedora-bootc:45`** (pin the major version). It is the image designed for derivation. Its update channel is "your image". It honours `/etc/containers/policy.json` directly, and Zincati is not involved.
- **Second choice: uCore.** Take it only if its extras are wanted and the stock Fedora kernel is kept. Its extras are ZFS, Tailscale, Cockpit, firewalld and moby. A Raspberry Pi downstream kernel would break uCore's prebuilt ZFS kmods.

### Cited Findings

#### Quick-reference table (verified 2026-12-06)

| Candidate | `FROM` reference(s) | Architectures in the manifest list | Moving tags / streams | Current content | Observed rebuild cadence | arm64 compressed size | Officially meant to be derived from? |
|---|---|---|---|---|---|---|---|
| Fedora CoreOS | `quay.io/fedora/fedora-coreos:stable` (also `:testing`, `:next`, versioned tags like `:45.20261118.3.1`) | amd64, arm64, ppc64le, s390x | `stable`, `testing`, `next` (production); `testing-devel`, `next-devel`, `rawhide` (development) | `stable` = 45.20261118.3.1; `testing` = 45.20261201.2.1; `next` = 45.20261201.1.1; `rawhide` = 46.20261127.91.4 | Stable releases about every 2 weeks (see below) | ~857 MB, 304 layers | Not primarily. It is "configure, don't derive", and heavy customisation is pointed at fedora-bootc. |
| Fedora IoT | `quay.io/fedora/fedora-iot:45` (`:latest` = 45; `:46` = `:rawhide`; also `:44`, `:43`; per-arch tags such as `:45-aarch64`) | amd64, arm64 (no ppc64le/s390x for 44+) | Fedora major-version tags | 45.20261205.0, kernel 7.3.6-300.fc45 | Daily (tag history 2026-11-22 to 2026-12-05) | ~936 MB, 65 layers | The docs say you "can now create Fedora IoT bootc images". The Raspberry Pi example, however, derives from fedora-bootc. |
| fedora-bootc | `quay.io/fedora/fedora-bootc:45` (`:latest` = 45; `:46` = `:rawhide`; `:44`, `:43`, `:42`; per-arch tags) | amd64, arm64, ppc64le, s390x | Fedora major-version tags | 45.20261205.0, kernel 7.3.6-300.fc45 | Daily | ~1029 MB, 65 layers | Yes. This is the primary purpose. |
| uCore | `ghcr.io/ublue-os/ucore-minimal:stable`, `ghcr.io/ublue-os/ucore:stable`, `ghcr.io/ublue-os/ucore-hci:stable` (also `:testing`, `:lts`, and `-nvidia` variants) | amd64, arm64 | `stable`, `testing`, `lts` | 45.20261118.3.1, the same as FCOS stable; built 2026-12-06 | Daily CI rebuild | minimal ~1269 MB; ucore ~1806 MB; hci ~2121 MB | Yes. It is a Universal Blue image, built from a Containerfile `FROM` FCOS. |
| CentOS Stream bootc (fallback) | `quay.io/centos-bootc/centos-bootc:stream10` (alias `:c10s`; also `:stream9` / `:c9s`) | amd64, arm64, ppc64le, s390x | Stream major version | `org.opencontainers.image.version=10`; arm64 image created 2026-11-13 | Not established | ~840 MB, 66 layers | Yes |

#### Fedora CoreOS

- **Tags and architectures.** The `quay.io/fedora/fedora-coreos` tags are `stable`, `testing`, `next`, `testing-devel`, `next-devel` and `rawhide`, plus versioned tags. The `stable` manifest list contains amd64, ppc64le, arm64 and s390x. The tag-to-version mapping on 2026-12-06 is in the table above. — [quay.io fedora-coreos tags](https://quay.io/repository/fedora/fedora-coreos?tab=tags); [tag API](https://quay.io/api/v1/repository/fedora/fedora-coreos/tag/)
- **arm64 image labels.** The arm64 `stable` image config carries:
  - `com.coreos.stream=stable`
  - `containers.bootc=1`
  - `ostree.bootable=1`
  - `org.opencontainers.image.version=45.20261118.3.1`
  - `org.opencontainers.image.source=https://github.com/coreos/fedora-coreos-config`

  Its history shows a buildah build. — [quay.io fedora-coreos](https://quay.io/repository/fedora/fedora-coreos?tab=tags)
- **Built with a Containerfile.** FCOS itself is now built with a Containerfile, using `podman build` and `build-rootfs` with an optional `chunkah` chunker. — [fedora-coreos-config Containerfile](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/Containerfile)
- **Relationship to fedora-bootc.** FCOS overrides settings "from bootc minimal-plus". — [coreos-bootc-delta.yaml](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/manifests/coreos-bootc-delta.yaml)
- **Streams.** Production streams are `stable`, `testing` and `next`. Software flows `next` → `testing` → `stable`. Switching streams uses `rpm-ostree rebase "ostree-image-signed:docker://quay.io/fedora/fedora-coreos:${STREAM}"`. — [FCOS docs: update-streams.adoc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/update-streams.adoc) (rendered: https://docs.fedoraproject.org/en-US/fedora-coreos/update-streams/)
- **Stream metadata for aarch64.** `stable.json` was last modified 2026-12-03. Its aarch64 release is 45.20261118.3.1. aarch64 artifacts exist for applehv, aws, azure, gcp, hetzner, hyperv, kubevirt, metal, openstack, oraclecloud and qemu. The metal formats are `raw.xz`, `4k.raw.xz`, `iso` and `pxe`. — [stable.json](https://builds.coreos.fedoraproject.org/streams/stable.json)
- **Recent stable builds**, newest first: 45.20261118.3.1, 45.20261030.3.1, 44.20261023.3.1, 44.20261012.3.1, 44.20260928.3.2, and so on. — [stable builds.json](https://builds.coreos.fedoraproject.org/prod/streams/stable/builds/builds.json)
- **Stance on derivation.** The FCOS FAQ says that if you need "to heavily customize Fedora CoreOS beyond what OS extensions provide, it might make more sense to instead build on top of Fedora Bootc directly". The stated long-term goal is to have FCOS "build on top of Fedora Bootc both literally and in the broader sense". — [FCOS FAQ source](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/faq.adoc)
- **Missing layering page.** The FCOS docs repository on 2026-12-06 has no page about building derived/layered images (no `layering.adoc`). The only related page is `os-extensions.adoc`, which points to Fedora bootc for "nontrivial changes". — [fedora-coreos-docs pages tree](https://github.com/coreos/fedora-coreos-docs/tree/main/modules/ROOT/pages); [os-extensions.adoc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/os-extensions.adoc)
- **Derivation is still supported in practice.** CoreOS documents a Containerfile flow with `FCOS_CONTAINER='quay.io/fedora/fedora-coreos:stable'` and `podman build --from $FCOS_CONTAINER`. Disk images are then built from the derived image with `custom-coreos-disk-images.sh --ociarchive ... --platforms qemu|metal|live --osname=fedora-coreos`. — [custom-coreos-disk-images README](https://github.com/coreos/custom-coreos-disk-images)

#### Fedora IoT and its relationship to fedora-bootc

- **Tags.** `quay.io/fedora/fedora-iot` has these tags:
  - `latest` = `45`; `46` = `rawhide`; `44`; `43`; `42`; `41`.
  - Per-arch tags such as `45-aarch64` and `45-x86_64`.
  - Old dated tags such as `43.20250718.0`.
  - The `45` manifest list contains only arm64 and amd64. — [quay.io fedora-iot tags](https://quay.io/repository/fedora/fedora-iot?tab=tags)
- **arm64 labels for `45`.** `containers.bootc=1`, `ostree.bootable=true`, `org.opencontainers.image.version=45.20261205.0`, and `ostree.linux=7.3.6-300.fc45.aarch64`. — [quay.io fedora-iot](https://quay.io/repository/fedora/fedora-iot?tab=tags)
- **Stale `44` tag.** `fedora-iot:44` was last modified 2026-10-30, while `fedora-iot:45` and `fedora-bootc:44` were updated on 2026-12-05. — [quay.io fedora-iot tag API](https://quay.io/api/v1/repository/fedora/fedora-iot/tag/); [quay.io fedora-bootc tag API](https://quay.io/api/v1/repository/fedora/fedora-bootc/tag/)
- **Production flow.** The bootc base images are built by the IoT pungi compose ("Pungi-IoT + cloud-image-uploader → quay.io/fedora/fedora-bootc (Production)").
  - The uploader maps subvariant `base` → repo `fedora-bootc` and `IoT` → repo `fedora-iot`.
  - It pushes to `registry.fedoraproject.org` and `quay.io/fedora`.
  - Tags are `<version>` plus `latest` for the current stable release and `rawhide` for Rawhide.
  - A Konflux flow publishes development images, including a `fedora-bootc-<version>-iot` variant, to `quay.io/bootc-devel/...`. The stated goal is "to move to Konflux and deprecate the Pungi-IoT mechanism".

  Source: [base-images RELEASE.md](https://forge.fedoraproject.org/iot/base-images/src/branch/main/RELEASE.md)
- **IoT treefile.** The IoT image includes `base-images/minimal-plus/manifest.yaml`, `fedora-includes/generic.yaml`, `standard/persistent-journal.yaml` and `iot-packages.yaml`. It does not include the `standard` tier. — [fedora-iot-bootc.yaml](https://forge.fedoraproject.org/iot/fedora-iot-bootc/src/branch/main/fedora-iot-bootc.yaml)
- **Shared kernel and compose.** fedora-bootc:45 and fedora-iot:45 had the same compose version (45.20261205.0) and the same kernel (7.3.6-300.fc45) on 2026-12-06. — [quay.io fedora-bootc](https://quay.io/repository/fedora/fedora-bootc?tab=tags); [quay.io fedora-iot](https://quay.io/repository/fedora/fedora-iot?tab=tags)
- **What the IoT docs say about bootc:**
  - "you can now create Fedora IoT `bootc` images"
  - "`bootc` is part of the standard Fedora IoT distribution"
  - "Using `bootc` with Fedora IoT currently requires that you have already provisioned a device with Fedora IoT"

  Sources: [IoT docs: fedora-iot-bootc (pot source)](https://forge.fedoraproject.org/localization-docs/iot/src/branch/main/pot/master/pages/fedora-iot-bootc.pot); [IoT docs: Raspberry Pi example (pot source)](https://forge.fedoraproject.org/localization-docs/iot/src/branch/main/pot/master/pages/fedora-iot-bootc-raspberry-pi-example.pot) (rendered: https://docs.fedoraproject.org/en-US/iot/fedora-iot-bootc-raspberry-pi-example/)
- **The IoT Raspberry Pi example builds `FROM quay.io/fedora/fedora-bootc:latest`, not fedora-iot.** It uses `podman build --platform linux/arm64`, then runs `bootc switch quay.io/username/bootc-test-image:latest` on the Pi. It notes the example "does not include all of the RPMs included as part of Fedora IoT". — [IoT Raspberry Pi example (pot)](https://forge.fedoraproject.org/localization-docs/iot/src/branch/main/pot/master/pages/fedora-iot-bootc-raspberry-pi-example.pot)
- **The IoT Quay example is dated.** It builds IoT from scratch, `FROM quay.io/fedora-testing/fedora-bootc:rawhide-standard`, with `bootc-base-imagectl build-rootfs --manifest=fedora-iot`. None of the 43 IoT doc pages references `quay.io/fedora/fedora-iot`. — [IoT Quay example (pot)](https://forge.fedoraproject.org/localization-docs/iot/src/branch/main/pot/master/pages/fedora-iot-bootc-quay-example.pot); [IoT docs pot directory](https://forge.fedoraproject.org/localization-docs/iot/src/branch/main/pot/master/pages)
- **IoT 45 GA artifacts.** The aarch64 images directory contains `Fedora-IoT-raw-45-20261031.0.aarch64.raw.xz`, `Fedora-IoT-bootc-aarch64-45.20261031.0.ociarchive` and `Fedora-base-bootc-aarch64-45.20261031.0.ociarchive`. — [dl.fedoraproject.org IoT 45 aarch64 images](https://dl.fedoraproject.org/pub/alt/iot/45/IoT/aarch64/images/)

#### fedora-bootc

- **Tags and architectures.** `quay.io/fedora/fedora-bootc` tags: `latest` = `45`; `46` = `rawhide`; `44`; `43`; `42`; `41`; and per-arch tags. The `45` list contains arm64, ppc64le, s390x and amd64. The arm64 version is 45.20261205.0, with kernel 7.3.6-300.fc45. — [quay.io fedora-bootc tags](https://quay.io/repository/fedora/fedora-bootc?tab=tags)
- **Daily rebuilds.** Tag history shows a new `45` digest every day from 2026-11-22 to 2026-12-05. The same holds for `fedora-iot:45`. — [quay tag history API (fedora-bootc)](https://quay.io/api/v1/repository/fedora/fedora-bootc/tag/?specificTag=45&onlyActiveTags=false); [same for fedora-iot](https://quay.io/api/v1/repository/fedora/fedora-iot/tag/?specificTag=45&onlyActiveTags=false)
- **Tiers.** The published `quay.io/fedora/fedora-bootc` image is the **standard** tier. Standard inherits from `minimal-plus`, which inherits from `minimal`. `minimal-plus` "is intended to be the shared base used by all image-based Fedora variants (IoT, Atomic Desktops, and CoreOS)". — [base-images README](https://forge.fedoraproject.org/iot/base-images/src/branch/main/README.md)
- **Designed for derivation.** "The current default user experience is to build *layered* images on top of the official binary base images". — [base-images README](https://forge.fedoraproject.org/iot/base-images/src/branch/main/README.md)
- **Bootc vs CoreOS, per the bootc docs.** Fedora bootc "emphasizes users *deriving* from our container base image, making arbitrary, potentially large changes", while FCOS "generally emphasizes users *configuring* an image pre-built by Fedora". The docs' comparison table also lists "Automatic updates, but for *your* image" (bootc) against "Automatic updates from Fedora" (FCOS). — [Fedora bootc docs: fedora-coreos.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/fedora-coreos.adoc)

#### uCore

- **Tags and architectures.** `ghcr.io/ublue-os/ucore-minimal`, `ucore` and `ucore-hci` each publish `stable`, `testing` and `lts` manifest lists containing amd64 and arm64. `ucore-minimal:stable-nvidia` is also multi-arch. A `stable-zfs` tag still resolves but is not documented. — [ghcr.io registry API](https://ghcr.io/v2/ublue-os/ucore/manifests/stable) (needs an anonymous token); [ucore package page](https://github.com/ublue-os/ucore/pkgs/container/ucore)
- **Documented streams.** `lts`, `stable` ("recommended for most machines") and `testing` ("receives changes first"), plus `-nvidia` and `-nvidia-lts` variants. "The multi-architecture manifest selects x86_64 or aarch64 automatically". — [projectucore.org images](https://projectucore.org/docs/images/)
- **What `lts` means.** "lts uses stable CoreOS base with longterm kernel" (`KERNEL_FLAVOR` `longterm-6.18`). `stable`/`testing` use the stock CoreOS kernel of that stream. — [uCore Justfile](https://github.com/ublue-os/ucore/blob/main/ucore/Justfile)
- **Build schedule and runners.** Builds run daily: `lts` at 02:45 UTC and `stable` at 02:50 UTC. Each covers `arch: '["aarch64","x86_64"]'`. aarch64 builds run natively on `ubuntu-26.04-arm` GitHub runners. — [build-stable.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/build-stable.yml); [build-lts.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/build-lts.yml); [reusable-build.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/reusable-build.yml)
- **Base image.** The upstream image is `quay.io/fedora/fedora-coreos:<version>`, used as `FROM UPSTREAM_IMAGE AS ucore-minimal`. `ucore` builds `FROM ucore-minimal`, and `ucore-hci` builds `FROM ucore`. Each stage ends with `bootc container lint`. — [Containerfile.in](https://github.com/ublue-os/ucore/blob/main/ucore/Containerfile.in); [reusable-build.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/reusable-build.yml)
- **arm64 labels.** uCore arm64 images keep the FCOS labels, including `com.coreos.stream=stable` and `org.opencontainers.image.version=45.20261118.3.1`, and add their own `org.opencontainers.image.title`/`source`. — [ghcr.io ucore](https://github.com/ublue-os/ucore/pkgs/container/ucore)

#### CentOS Stream bootc (fallback)

- **Tags and architectures.** `quay.io/centos-bootc/centos-bootc:stream10` (alias `c10s`) and `:stream9` (alias `c9s`) are multi-arch: amd64, arm64, ppc64le and s390x. Images carry SBOM and attestation (`.sbom`, `.att`) tags. — [quay.io centos-bootc](https://quay.io/repository/centos-bootc/centos-bootc?tab=tags)
- **AlmaLinux build for Raspberry Pi.** AlmaLinux publishes an experimental EL bootc image for Raspberry Pi, `quay.io/almalinuxorg/almalinux-bootc-rpi` (tags `10`, `10.3`, `9`, `9.9`, `latest`; arm64; `10.3.20261204.0`). It is built from `quay.io/centos-bootc/centos-bootc:stream10` as the builder and "tested on several rpi5 versions". — [quay.io almalinux-bootc-rpi](https://quay.io/repository/almalinuxorg/almalinux-bootc-rpi?tab=tags); [AlmaLinux bootc-images-rpi README](https://github.com/AlmaLinux/bootc-images-rpi)

### Inferences

- **FCOS stable cadence.** Stable releases appear roughly every two weeks: quay `stable` moved on about 2026-11-19 and again on 2026-12-03. This is inferred from tag timestamps and the builds list, not from a documented policy.
- **Base images move daily.** fedora-bootc and fedora-iot get a new digest every day. A derived image that rebuilds daily, as the repo's existing x86_64 images do, will track them closely. For uCore, the effective cadence is FCOS's two-week stable releases plus uCore's daily rebuild of its own additions.
- **IoT is a supported but thinly documented derivation target.** Fedora's own IoT Raspberry Pi bootc example uses fedora-bootc, and the docs never mention `quay.io/fedora/fedora-iot`. The stale `:44` tag is further evidence. Deriving from `quay.io/fedora/fedora-iot:45` works technically: it has the bootc label and is rebuilt daily.
- **Pin the major version.** Use `:45`, not `:latest`, so the Fedora 46 rebase in about April/May 2027 is a deliberate change. This matches how fedora-bootc tags are produced ("Current Stable → `<version>`, `latest`").

### Gaps

- I did not verify that `registry.fedoraproject.org/fedora-bootc` and `registry.fedoraproject.org/fedora-iot` exist as mirrors. They are named in RELEASE.md only. (UNVERIFIED)
- I found no documented release cadence for fedora-bootc or fedora-iot stable tags. The daily rebuild is observed, not documented.
- I could not establish the cadence of `centos-bootc:stream10`; only one image creation date was checked.

## 2. First-boot provisioning: Ignition/Butane vs kickstart vs bootc-image-builder config vs systemd-firstboot/zezere, on a raw-flashed SD card or NVMe

### Takeaway

FCOS and uCore provision **only with Ignition**. Fedora IoT ships Ignition too, along with `ignition-edge` and FDO. fedora-bootc and CentOS bootc ship **no first-boot agent**; credentials are baked in at disk-image build time instead, through an image-builder blueprint, kickstart, or `bootc install --root-ssh-authorized-keys`.

With no metadata service, as on a Pi, Ignition on the `metal` platform takes its config from one of two places:
- the `ignition.config.url` kernel argument (or `ignition.config.device` plus `ignition.config.path`), or
- FCOS's own convention: a file at `ignition/config.ign` on the partition labelled `boot`. This is what `coreos-installer --ignition-file` writes.

For a raw-flashed custom image, the simplest robust option is a blueprint user and SSH key baked in by image-builder (fedora-bootc). For FCOS/uCore-derived images it is dropping `config.ign` onto the boot partition.

### Cited Findings

#### Ignition (FCOS, uCore, IoT)

- **FCOS provisions only with Ignition.** "Fedora CoreOS is provisioned with Ignition. Existing cloud-init configurations are not supported". — [FCOS FAQ](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/faq.adoc)
- **Ignition on bare metal (`metal`).** "Use the `ignition.config.url` kernel parameter … Alternatively, use `ignition.config.device` (a disk-by-label name, e.g. `CONFIG`) and `ignition.config.path` (… e.g. `/ignition/config.ign`) to load the configuration from a locally attached device. Both parameters must be provided together." — [Ignition supported-platforms.md](https://github.com/coreos/ignition/blob/main/docs/supported-platforms.md)
- **Butane at boot.** Ignition accepts Butane YAML as well as Ignition JSON from every config source, including `ignition.config.url`, `ignition.config.device` and `user.ign`. "Butane configs are transpiled automatically at boot (Ignition 2.27.0 and later)". `local:` file references still need ahead-of-time `butane --files-dir`. — [Ignition operator-notes.md](https://github.com/coreos/ignition/blob/main/docs/operator-notes.md)
- **Current versions.** Ignition v2.28.0 (2026-10-15) and Butane v0.29.0 (2026-07-07). — [Ignition releases](https://github.com/coreos/ignition/releases); [Butane releases](https://github.com/coreos/butane/releases)
- **Where FCOS looks for a config on disk.** On a non-live boot, FCOS's initramfs script mounts `/dev/disk/by-label/boot` read-only and copies `${bootmnt}/ignition/config.ign` to `/usr/lib/ignition/user.ign`. — [coreos-ignition-setup-user.sh](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/overlay.d/05core/usr/lib/dracut/modules.d/35coreos-ignition/coreos-ignition-setup-user.sh)
- **FCOS Raspberry Pi 4 flow.** The SD card or USB disk is prepared on another machine with `sudo coreos-installer install -a aarch64 -s $STREAM -i config.ign $FCOSDISK`. Firmware files are then copied to the EFI partition, for U-Boot, or EDK2 UEFI firmware is used. — [FCOS docs: provisioning-raspberry-pi4.adoc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/provisioning-raspberry-pi4.adoc)
- **No Pi 5 page in FCOS docs.** The page list contains only `provisioning-raspberry-pi4.adoc`. — [fedora-coreos-docs pages tree](https://github.com/coreos/fedora-coreos-docs/tree/main/modules/ROOT/pages)
- **PXE kernel arguments.** PXE images made with `coreos-installer pxe customize` must have "`ignition.firstboot ignition.platform.id=metal`" on the kernel command line. — [FCOS docs: bare-metal.adoc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/bare-metal.adoc)

#### uCore install flow

- **Install path.** Write a Butane file from the auto-rebase template (SSH key plus password hash), compile it, then install with `sudo coreos-installer install /dev/... --ignition-file ucore-autorebase.ign` from the **FCOS** live ISO.
- **First boot.** Two systemd units run. `ucore-unsigned-autorebase.service` rebases to `ostree-unverified-registry:ghcr.io/ublue-os/ucore:stable` and reboots. `ucore-signed-autorebase.service` then rebases to `ostree-image-signed:docker://ghcr.io/ublue-os/ucore:stable` and reboots again.
- **Unsupported rebase paths.** Rebasing directly from Fedora IoT or Atomic desktops is "unsupported. Reinstall".

Sources: [projectucore.org first-install](https://projectucore.org/docs/first-install/); [ucore-autorebase.butane](https://github.com/ublue-os/ucore/blob/main/examples/ucore-autorebase.butane)

- **uCore disk images.** uCore CI also builds aarch64 and x86_64 disk images with `custom-coreos-disk-images` (a git submodule): `-metal.<arch>.raw.zst`, `-qemu.<arch>.qcow2.zst` and `-live-iso.<arch>.iso.zst`. They are attached and signed as OCI artifacts (`--artifact-type application/vnd.ublue.ucore.disk.$file_type+zstd`). — [build-disk-images.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/build-disk-images.yml); [uCore Justfile](https://github.com/ublue-os/ucore/blob/main/ucore/Justfile); [.gitmodules](https://github.com/ublue-os/ucore/blob/main/.gitmodules)

#### Fedora IoT

- **Provisioning packages.** The IoT image package set includes `ignition`, `ignition-edge`, `fdo-client`, `fdo-owner-cli`, `greenboot` and `greenboot-default-health-checks`. On aarch64 it adds `arm-image-installer`, `bcm283x-firmware`, `optee_client` and `uboot-images-armv8`. — [base-images iot/manifest.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/iot/manifest.yaml)
- **Ignition with the raw image.** "As the device boots, edit the kernel args and add the url to your ignition config, for example: `ignition.config.url=http://192.168.122.1/fiot.ign`". The Simplified Provisioner ISO instead takes `coreos.inst.install_dev` plus the Ignition URL kernel parameters. — [IoT docs: ignition-device-setup (pot)](https://forge.fedoraproject.org/localization-docs/iot/src/branch/main/pot/master/pages/ignition-device-setup.pot)
- **Raw-image tooling.** IoT documents `arm-image-installer` for writing raw images, with `--addkey /path/to/ssh-public-key` and `--target=` (for example `rpi3`). — [IoT docs: physical-device-setup (pot)](https://forge.fedoraproject.org/localization-docs/iot/src/branch/main/pot/master/pages/physical-device-setup.pot)
- **zezere.** It does not appear in the current IoT package manifest. None of the 43 current IoT doc page templates contains the string "zezere". — [iot/manifest.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/iot/manifest.yaml); [IoT docs pot directory](https://forge.fedoraproject.org/localization-docs/iot/src/branch/main/pot/master/pages)

#### fedora-bootc and CentOS bootc

- **No cloud agents by default.** The image "does *not* include hypervisor specific agents". Ignition is described as an agent that does not "actively conflict" with bootc. — [Fedora bootc docs: base-images.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/base-images.adoc); [cloud-agents.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/cloud-agents.adoc)
- **Ignition and Zincati on fedora-bootc are future work.** "It will eventually be possible to layer Ignition and e.g. Zincati on top if desired." — [FCOS FAQ](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/faq.adoc)
- **No default credentials.** "There are no default interactive users other than root in the base image … no hardcoded credentials (passwords or SSH keys)". — [Fedora bootc docs: getting-started.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/getting-started.adoc)
- **systemd-firstboot is disabled.** The `minimal` tier removes `/usr/lib/systemd/system/sysinit.target.wants/systemd-firstboot.service` from the systemd package. — [base-images minimal/manifest.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/minimal/manifest.yaml)
- **Install-time options.**
  - Kickstart: the `ostreecontainer --url <image>` verb, with `sshkey --username root "<key>"`.
  - `bootc install to-disk` with `--root-ssh-authorized-keys`.
  - `bootc install to-disk` run from the FCOS Live ISO, with an Ignition config injected into the live environment.

  Source: [Fedora bootc docs: bare-metal.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/bare-metal.adoc)
- **Raw images from bootc-image-builder.** bootc-image-builder can generate `raw` disk images. Fedora base images "do not specify a default root filesystem", so `bootc-image-builder` and `bootc install to-disk` "require explicit configuration". — [Fedora bootc docs: provisioning-generic.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/provisioning-generic.adoc)
- **bootc-image-builder has been merged into `image-builder`.**
  - The `quay.io/centos-bootc/bootc-image-builder` container is now a compatibility wrapper, and "the goal is to eventually retire it".
  - New usage is `image-builder build --bootc-ref <image> --blueprint ./blueprint.toml --bootc-default-fs ext4 raw`, or the container `ghcr.io/osbuild/image-builder-cli`.
  - `--target-arch` became `--arch`.
  - The implicit `/config.toml` became an explicit `--blueprint`.

  Sources: [image-builder bootc-image-builder/README.md](https://github.com/osbuild/image-builder/blob/main/bootc-image-builder/README.md); [migration guide](https://github.com/osbuild/image-builder/blob/main/doc/20-advanced/20-bootc/50-migration.md)
- **Current image-builder release:** v91.0.0 (2026-11-16). — [image-builder releases](https://github.com/osbuild/image-builder/releases)
- **Blueprint user and SSH key.** Format: `[[customizations.user]]` with `name = "user"` and `key = "ssh-ed25519 AAAAC..."`. — [image-builder doc/01-usage.md](https://github.com/osbuild/image-builder/blob/main/doc/01-usage.md)
- **Configuration read from the image.** image-builder reads `/usr/lib/image-builder/bootc/disk.yaml` from the container to define the partition table. The legacy path is `/usr/lib/bootc-image-builder`. — [Sources of Configuration](https://github.com/osbuild/image-builder/blob/main/doc/20-advanced/20-bootc/05-sources-of-configuration.md)

#### Pi-specific example (EL)

- **AlmaLinux RPi bootc image.**
  - It ships a bootstrap raw image with a cloud-init `user-data` file on the boot media: "register SSH public key *before* inserting SD card".
  - Its README says "bootc-image-builder alone isn't enough to build a raw boot image" for the Pi, because of firmware handling.

  Sources: [AlmaLinux bootc-images-rpi README](https://github.com/AlmaLinux/bootc-images-rpi); [10-rpi bootstrap README.txt](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/10-rpi/bootstrap-image/README.txt)

### Inferences

- **Ignition config on a raw-flashed FCOS/uCore-derived image.** Placing `config.ign` at `/ignition/config.ign` on the partition labelled `boot` reproduces exactly what `coreos-installer -i` does, so it should work with no kernel-argument editing. This is based on the setup script above. The Pi 5 boot chain (firmware, then U-Boot/EDK2, then GRUB) still has to reach the FCOS initramfs. Also, Ignition runs only on the first boot (`ignition.firstboot`).
- **fedora-bootc on a Pi.** An image-builder blueprint user is the most self-contained option: no network fetch and no first-boot agent. A blueprint, however, is fixed per built disk image. For per-device secrets, a small first-boot unit that reads a file from the FAT boot partition, as AlmaLinux does with cloud-init `user-data`, is a common pattern. Layering Ignition into a fedora-bootc image is described as a future possibility, not a supported path.
- **IoT.** IoT is the only Fedora option that combines Ignition (URL karg) with a ready-made aarch64 raw image. But that raw image is Fedora IoT, not the custom image. A custom image would still need `bootc switch` after first boot, which is the flow the IoT docs describe, or a custom disk build.

### Gaps

- I did not verify whether `coreos-installer install --image-file <custom raw>` and `custom-coreos-disk-images` output boot on a Pi 5. Pi 5 boot-chain facts are being researched separately. (UNVERIFIED)
- I did not verify whether image-builder can produce a Pi 5-bootable raw image without extra firmware steps for any Fedora base. The AlmaLinux README says no for its image. (UNVERIFIED for Fedora)
- I did not verify whether Fedora IoT's `ignition-edge` adds config sources beyond the `metal` ones, such as a file on removable media. (UNVERIFIED)

## 3. Automatic updates (Zincati/Cincinnati vs bootc-fetch-apply-updates.timer vs rpm-ostreed policy vs uCore) and greenboot health checks / rollback

### Takeaway

Each base updates differently:
- **Zincati (FCOS) only follows Fedora's Cincinnati graph.** It is unusable for a third-party image. Left enabled on an FCOS-derived image, the source code shows it would rebase the machine back to `quay.io/fedora/fedora-coreos:<stream>`.
- **uCore** disables Zincati and uses `rpm-ostreed-automatic.timer` with `AutomaticUpdatePolicy=stage`, which stages updates but does not reboot.
- **fedora-bootc (standard)** enables `bootc-fetch-apply-updates.timer` by default. That timer checks, downloads and reboots, following whatever image the host was switched to.
- **Fedora IoT** defaults to rpm-ostreed policy `none`.

Only Fedora IoT includes greenboot (greenboot-rs, which supports bootc since Fedora 43). FCOS, uCore and fedora-bootc do not ship it.

### Cited Findings

#### Fedora CoreOS: Zincati

- **Auto-update components.** FCOS auto-updates through rpm-ostree and Zincati. Zincati "continually checks for OS updates and applies them via rpm-ostree". Its reboot strategies are immediate, an external lock manager (FleetLock), or periodic maintenance windows. — [FCOS docs: auto-updates.adoc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/auto-updates.adoc)
- **OCI-only, stream from a label.** Zincati refuses non-OCI deployments ("Zincati only support bootable OCI containers and not ostree remotes"). It reads the stream from the `com.coreos.stream` label in the booted image's config, falling back to a `fedora-coreos.stream` manifest annotation. — [zincati src/rpm_ostree/cli_status.rs](https://github.com/coreos/zincati/blob/main/src/rpm_ostree/cli_status.rs)
- **Graph payloads.** Cincinnati graph nodes must use the OCI scheme. The payload is an OCI pullspec, for example `quay.io/fedora/fedora-coreos@sha256:...`. — [zincati src/rpm_ostree/mod.rs](https://github.com/coreos/zincati/blob/main/src/rpm_ostree/mod.rs)
- **Rebase on mismatch.** When staging an update, Zincati builds `registry/repository:stream` from the graph payload. If that does not equal the booted image reference, it issues `rpm-ostree rebase --lock-finalization` to that reference. The code comment covers the case "The image name we are following has changed (new registry, new name)". — [zincati src/rpm_ostree/actor.rs](https://github.com/coreos/zincati/blob/main/src/rpm_ostree/actor.rs)
- **Latest release:** Zincati v0.0.32 (2026-02-02). — [zincati releases](https://github.com/coreos/zincati/releases)
- **Disabled off production streams.** FCOS builds for streams other than stable/testing/next write `/etc/zincati/config.d/90-disable-on-non-production-stream.toml` with `updates.enabled = false`. — [fedora-coreos.yaml](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/manifests/fedora-coreos.yaml)

#### uCore: rpm-ostreed staging

- **Build steps.** uCore's post-install script runs `systemctl disable zincati.service` and `systemctl enable rpm-ostreed-automatic.timer`, and sets `AutomaticUpdatePolicy=stage` in `/etc/rpm-ostreed.conf`. It also masks `coreos-container-signing-migration-motd.service` and `coreos-oci-migration-motd.service`, and disables `docker.socket` and `tuned.service`. — [post-install-ucore-minimal.sh](https://github.com/ublue-os/ucore/blob/main/ucore/post-install-ucore-minimal.sh)
- **Documented behaviour.** "Zincati automatic updates and reboots are disabled. Staged updates come through rpm-ostreed." — [projectucore.org images](https://projectucore.org/docs/images/)

#### fedora-bootc: bootc-fetch-apply-updates

- **Enabled by preset.** The standard tier writes `/usr/lib/systemd/system-preset/86-bootc-standard.preset` containing `enable bootc-fetch-apply-updates.timer`. — [base-images standard/systemd-presets.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/standard/systemd-presets.yaml)
- **Docs.** "By default, the OS performs continual auto-updates via a stock copy of the upstream `bootc-fetch-apply-updates.timer`". `podman-auto-update.timer` can be enabled for application containers. — [Fedora bootc docs: auto-updates.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/auto-updates.adoc)
- **What the service does.** It will "Check the source registry for an updated container image; If one is found, download it; Reboot". The upstream timer is "enabled for daily updates". The steps can be decoupled with `bootc upgrade --check`, `bootc upgrade` and `bootc upgrade --apply`. — [bootc-fetch-apply-updates.service(5)](https://github.com/bootc-dev/bootc/blob/main/docs/src/man/bootc-fetch-apply-updates.service.5.md)
- **Latest bootc release:** v1.17.5 (2026-11-20). — [bootc releases](https://github.com/bootc-dev/bootc/releases)
- **Bootloader updates.** The `minimal` tier presets `bootloader-update.service` on Fedora 43 and later. — [base-images minimal/systemd-presets.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/minimal/systemd-presets.yaml)

#### Fedora IoT: rpm-ostreed policy

- **IoT does not get the standard preset.** The IoT image does not include `standard/systemd-presets.yaml`; its includes are `minimal-plus`, `generic`, `persistent-journal` and `iot-packages`. — [fedora-iot-bootc.yaml](https://forge.fedoraproject.org/iot/fedora-iot-bootc/src/branch/main/fedora-iot-bootc.yaml)
- **IoT docs on auto-updates.** "A `rpm-ostreed` service is available to monitor for upgrades automatically". The policies listed are `none` ("This is the default policy"), `check`, `stage` and `apply` ("same as stage but also initiates the reboot"). — [IoT docs: applying-updates-UG (pot)](https://forge.fedoraproject.org/localization-docs/iot/src/branch/main/pot/master/pages/applying-updates-UG.pot)

#### Greenboot

- **Only in IoT.** Greenboot is in the IoT package set (`greenboot`, `greenboot-default-health-checks`). — [iot/manifest.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/iot/manifest.yaml)
  - It is absent from the FCOS manifests (fedora-coreos-config manifests searched): [fedora-coreos-config manifests](https://github.com/coreos/fedora-coreos-config/tree/testing-devel/manifests)
  - It is absent from the fedora-bootc minimal, minimal-plus and standard manifests: [base-images](https://forge.fedoraproject.org/iot/base-images)
  - It is absent from the uCore install scripts: [uCore ucore/ dir](https://github.com/ublue-os/ucore/tree/main/ucore)
- **Greenboot-RS.** The Fedora 43 change "Greenboot-RS" is a Rust rewrite "designed for use with bootc and rpm-ostree based systems". It provides "health check and rollback functionality to bootc and rpm-ostree based systems", and Bash greenboot "is now included with every Fedora IoT installation". — [Fedora change: Greenboot RS](https://fedoraproject.org/wiki/Changes/Greenboot_RS_Change_Proposal)
- **Package state.** `greenboot-0.16.7-0.fc45` is in Fedora 45 updates-testing. Its changelog mentions "Added detection of grub fallback on faulty kernel" and rollback-trigger fixes. — [packages.fedoraproject.org greenboot (greenboot-rs) F45](https://packages.fedoraproject.org/pkgs/greenboot-rs/greenboot/fedora-45-updates-testing.html)

### Inferences

- **Disable Zincati in any FCOS-derived image.** A derived image inherits the `com.coreos.stream` label, which uCore's images show. A Zincati left running would therefore query Fedora's graph and, at the next FCOS release, rebase from `ghcr.io/<you>/<image>` to `quay.io/fedora/fedora-coreos:stable`, silently dropping the custom image. Disabling Zincati, as uCore does, or overriding the label is mandatory. This is inferred from the code. No documentation was found that states it.
- **Unattended reboots.** Neither the fedora-bootc default (fetch, apply and **reboot**) nor uCore's `stage` gives a health-checked automatic reboot. For an unattended Pi there are two options:
  - Keep `bootc-fetch-apply-updates.timer` with a maintenance-window override.
  - Use `bootc upgrade` (stage) and reboot on a timer.
- **Adding greenboot.** Greenboot can be added to any Fedora base with `dnf install greenboot greenboot-default-health-checks` in the Containerfile. The changelog mentions "grub fallback". If the Pi 5 boot chain does not use GRUB, for example direct firmware boot of a downstream kernel, greenboot's automatic rollback may not function. (UNVERIFIED)
- **`apply` policy.** IoT's documented `apply` policy is not offered by uCore, which uses `stage`. I did not verify whether `apply` exists in current rpm-ostreed.

### Gaps

- I did not find documentation on whether Zincati can point at a self-hosted Cincinnati graph for a custom image. The FAQ mentions the server component "can be optionally self-hosted", which is a separate project from this. (UNVERIFIED)
- I could not find which boot-counting mechanism greenboot-rs uses on non-GRUB (U-Boot-only) boards. (UNVERIFIED)

## 4. Signed-image rebase: `ostree-image-signed:docker://ghcr.io/...` / `bootc switch` with a cosign-signed image and policy.json + registries.d baked in

### Takeaway

On **fedora-bootc, IoT and CentOS bootc**, a baked-in `/etc/containers/policy.json` with a `sigstoreSigned` rule for `ghcr.io/<owner>/<image>`, plus a `registries.d` file with `use-sigstore-attachments: true`, is honoured by both `bootc switch --enforce-container-sigpolicy` and `rpm-ostree rebase ostree-image-signed:docker://...`. This is the same mechanism the existing Universal Blue images use.

**FCOS-derived images, including uCore, carry a trap.** FCOS ships an `rpm-ostreed.service` drop-in that sets `CONTAINERS_POLICY_JSON=/usr/lib/coreos/coreos-containers-policy.json`. In that file the `docker` transport default is `insecureAcceptAnything` and only `quay.io/fedora/fedora-coreos` is pinned. rpm-ostree on an FCOS-derived image therefore ignores `/etc/containers/policy.json` unless the derived image removes or masks that drop-in, or edits that file. Whether uCore deals with this could not be verified.

### Cited Findings

#### bootc and ostree-ext policy handling

- **bootc reads the default policy.** "bootc honors the default `/etc/containers/policy.json` when fetching images. The upstream default … does not require signatures for generic images … it is however a very good idea for bootc users to enable signatures". — [bootc-security(7)](https://github.com/bootc-dev/bootc/blob/main/docs/src/bootc-security.7.md)
- **`bootc switch --enforce-container-sigpolicy`** "is the inverse of the previous `--target-no-signature-verification` (which is now a no-op)". On composefs, `--target-imgref` "cannot be combined with `--enforce-container-sigpolicy`". — [bootc-switch(8)](https://github.com/bootc-dev/bootc/blob/main/docs/src/man/bootc-switch.8.md)
- **Policy lookup order in ostree-ext** (shared by rpm-ostree and bootc): the `CONTAINERS_POLICY_JSON` env var first ("trusted, no existence check"), then `$XDG_CONFIG_HOME/containers/policy.json`, then `/etc/containers/policy.json`, then `/usr/share/containers/policy.json`. — [ostree-ext container/skopeo.rs](https://github.com/bootc-dev/bootc/blob/main/crates/ostree-ext/src/container/skopeo.rs)
- **The insecure-default guard.** In `ostree-image-signed` (`SignatureSource::ContainerPolicy`) mode, ostree-ext errors with "containers-policy.json specifies a default of `insecureAcceptAnything`; refusing usage". The check (`container_policy_is_default_insecure` → `is_default_insecure`) inspects the **top-level** `default` entry of the policy. — [ostree-ext container/store.rs](https://github.com/bootc-dev/bootc/blob/main/crates/ostree-ext/src/container/store.rs); [skopeo.rs](https://github.com/bootc-dev/bootc/blob/main/crates/ostree-ext/src/container/skopeo.rs)

#### FCOS signing policy

- **rpm-ostreed drop-in.** FCOS ships `/usr/lib/systemd/system/rpm-ostreed.service.d/coreos-containers-policy.conf` with `Environment=CONTAINERS_POLICY_JSON=/usr/lib/coreos/coreos-containers-policy.json`. The file is present on the `stable`, `testing` and `next` branches of fedora-coreos-config. Its own comment explains removal: `ln -s /dev/null /etc/systemd/system/rpm-ostreed.service.d/coreos-containers-policy.conf`. — [drop-in on stable branch](https://github.com/coreos/fedora-coreos-config/blob/stable/overlay.d/17fcos-container-signing/usr/lib/systemd/system/rpm-ostreed.service.d/coreos-containers-policy.conf)
- **Contents of `coreos-containers-policy.json`.**
  - Top-level `default` is `reject`.
  - `transports.docker[""]` is `insecureAcceptAnything`.
  - `quay.io/fedora/fedora-coreos` is `signedBy` with GPG keys `RPM-GPG-KEY-fedora-44/45/46-primary`.
  - Signatures come from the lookaside `https://builds.coreos.fedoraproject.org/prod/signatures/oci`, configured in `/etc/containers/registries.d/fedora-coreos.yaml`.

  Sources: [coreos-containers-policy.json](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/overlay.d/17fcos-container-signing/usr/lib/coreos/coreos-containers-policy.json); [registries.d/fedora-coreos.yaml](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/overlay.d/17fcos-container-signing/etc/containers/registries.d/fedora-coreos.yaml)
- **History of the drop-in.**
  - It changed from a bind-mount (`BindReadOnlyPaths=/usr/lib/coreos/coreos-containers-policy.json:/etc/containers/policy.json`) to the env var. The commit "rpm-ostreed: use env var rather than bind mounting" was first made 2026-08-25, reverted 2026-09-10, and re-applied 2026-09-30.
  - The first attempt broke upgrades ("refusing usage") until rpm-ostree picked up a newer ostree-ext.
  - The fix shipped in testing `44.20260829.2.3` and next `44.20260830.1.3`.

  Sources: [fedora-coreos-tracker #2218](https://github.com/coreos/fedora-coreos-tracker/issues/2218); [commit history of the drop-in](https://github.com/coreos/fedora-coreos-config/commits/testing-devel/overlay.d/17fcos-container-signing/usr/lib/systemd/system/rpm-ostreed.service.d/coreos-containers-policy.conf)
- **Signing migration.** FCOS ran a migration to `ostree-image-signed:docker://quay.io/fedora/fedora-coreos`. "Users that have disabled Zincati or use a non default ostree remote won't be migrated." — [coreos-container-signing-migration script](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/overlay.d/35container-signing-migration/usr/libexec/coreos-container-signing-migration)

#### uCore signing

- **Policy file.** uCore installs `ublue-os-signing`. At the end of the build it copies that package's policy to `/etc/containers/policy.json` and asserts that `.transports.docker["ghcr.io/ublue-os"]` contains a `sigstoreSigned` entry. — [cleanup.sh](https://github.com/ublue-os/ucore/blob/main/ucore/cleanup.sh); [install-ucore-minimal.sh](https://github.com/ublue-os/ucore/blob/main/ucore/install-ucore-minimal.sh)
- **What `ublue-os-signing` ships.** `/etc/containers/registries.d/ublue-os.yaml`, `/etc/pki/containers/ublue-os.pub`, `ublue-os-backup.pub`, `/usr/etc/containers/policy.json` and toolbx key files. It ships **no** rpm-ostreed drop-in. — [ublue-os/packages: ublue-os-signing](https://github.com/ublue-os/packages/tree/main/packages/ublue-os-signing)
- **Rebase commands.** uCore documents `sudo rpm-ostree rebase ostree-image-signed:docker://ghcr.io/ublue-os/ucore:stable`, and for bootc-managed hosts `sudo bootc switch --enforce-container-sigpolicy ghcr.io/ublue-os/ucore:stable`. The page does not mention the CoreOS policy override. — [projectucore.org rebasing](https://projectucore.org/docs/rebasing/)
- **How uCore signs.** Images are signed with a key, `cosign sign -y --key env://COSIGN_PRIVATE_KEY --new-bundle-format=false --use-signing-config=false`, using cosign v3.1.6. A `.sig` tag exists for the `stable` index digest of all three images. — [reusable-build.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/reusable-build.yml); [ghcr.io ucore](https://github.com/ublue-os/ucore/pkgs/container/ucore)
- **Verifying uCore.** Users verify with `cosign verify --key https://github.com/ublue-os/ucore/raw/main/cosign.pub ghcr.io/ublue-os/ucore:stable`. — [projectucore.org first-install](https://projectucore.org/docs/first-install/)

#### Fedora base images themselves

- **No cosign signatures on quay.** No `.sig`, `.att` or `.sbom` tags were present on `quay.io/fedora/fedora-bootc`, `fedora-iot` or `fedora-coreos` in the active-tag listing on 2026-12-06. `centos-bootc` does carry `.att` and `.sbom` tags. FCOS is instead signed with GPG simple-signing via the lookaside above. — [quay.io tag API for fedora-bootc](https://quay.io/api/v1/repository/fedora/fedora-bootc/tag/); [centos-bootc](https://quay.io/api/v1/repository/centos-bootc/centos-bootc/tag/)

### Inferences

- **What rpm-ostree actually checks on an FCOS-derived image.** rpm-ostreed would evaluate `coreos-containers-policy.json`, not the image's `/etc/containers/policy.json`. Because that file's top-level default is `reject`, the "refusing usage" guard does not trigger. Then `docker[""]=insecureAcceptAnything` matches `ghcr.io/<you>/...`. The result is that `rpm-ostree rebase ostree-image-signed:docker://ghcr.io/<you>/...` would be **accepted without verifying the cosign signature**. This follows from the code and config above; it was not tested.
- **The bootc CLI is probably unaffected.** The env var is set only for `rpm-ostreed.service`, so `bootc switch --enforce-container-sigpolicy` run from a shell would read `/etc/containers/policy.json`. (Inference, UNVERIFIED)
- **Fix for an FCOS/uCore-derived image.** Do one of the following:
  - Delete `/usr/lib/systemd/system/rpm-ostreed.service.d/coreos-containers-policy.conf` in the Containerfile, and merge the Fedora CoreOS GPG rule into your own `/etc/containers/policy.json` if you still want it.
  - Add your `ghcr.io/<owner>` `sigstoreSigned` rule to `/usr/lib/coreos/coreos-containers-policy.json`.

  Either way, test it on a VM by pushing an unsigned tag and confirming that the rebase is rejected.
- **fedora-bootc needs no special handling.** The repo's existing approach applies unchanged, because there is no FCOS drop-in. That approach is in `build_files/common.sh` and `live_iso/trust-payload.sh`: a policy.json `sigstoreSigned` entry with `matchRepository`, a `registries.d` file with `use-sigstore-attachments: true`, and the cosign public key.
- **Cosign v3 bundle format.** uCore's flags `--new-bundle-format=false --use-signing-config=false` suggest that cosign v3's default bundle format may not be consumed by containers/image `sigstoreSigned` verification, which reads the legacy `.sig` tag. If the repo's signing step uses cosign v3, check that it still produces the legacy `.sig` tag. (Inference, UNVERIFIED)

### Gaps

- I did not verify whether uCore hosts actually enforce uCore's policy during `rpm-ostree upgrade`. No uCore code that removes the FCOS drop-in was found in the repo tree. (UNVERIFIED)
- I did not confirm whether `bootc` on FCOS inherits the policy override through some other path. (UNVERIFIED)

## 5. Home-server fit: what each base includes out of the box, image size, what uCore adds, and uCore on aarch64

### Takeaway

The bases differ sharply in what they carry:
- **uCore** is the most "batteries included" home-server base: ZFS, Tailscale, Cockpit, firewalld, docker-compose/buildx plus FCOS's moby, WireGuard, and (in `ucore`) Samba, NFS, mergerfs and SnapRAID. It is published for arm64. It is also the largest: 1.3–2.1 GB compressed for arm64.
- **FCOS** brings podman, moby/docker, toolbox and WireGuard, but no firewalld or Cockpit.
- **fedora-bootc (standard)** brings podman, toolbox, NetworkManager and nftables/iptables. It has no firewalld, Cockpit or moby.
- **Fedora IoT** brings podman, firewalld, greenboot, Ignition, wifi/WWAN and Raspberry Pi 3/4 firmware/U-Boot, but no toolbox, Cockpit or moby.

All of them include podman, and therefore quadlet.

### Cited Findings

#### Fedora CoreOS contents

- **Packages from the FCOS manifest:** `moby-engine`, `containerd`, `zincati`, `wireguard-tools`, `iptables-nft iptables-services`, `btrfs-progs`, `nfs-client-utils` and `fedora-release-coreos`. — [fedora-coreos.yaml](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/manifests/fedora-coreos.yaml)
- **Toolbox** is included. — [user-experience.yaml](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/manifests/user-experience.yaml)
- **Container runtimes.** "Fedora CoreOS includes Docker and podman by default." — [FCOS FAQ](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/faq.adoc)
- **No firewalld.** FCOS decided in July 2024 that "Currently, we are not considering adding firewalld by default". — [fedora-coreos-tracker #1747](https://github.com/coreos/fedora-coreos-tracker/issues/1747)

#### The shared minimal-plus base and fedora-bootc standard

- **minimal-plus** (shared by IoT, FCOS and Atomic) includes `podman skopeo`, `crun criu`, `cryptsetup lvm2`, `zram-generator`, `iptables-nft`, `NetworkManager`, `openssh-server`, `linux-firmware`, `sudo`, `rpm-ostree` and `fwupd`. — [minimal-plus/manifest.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/minimal-plus/manifest.yaml)
- **standard** (the published fedora-bootc image) adds:
  - `NetworkManager-tui`, `NetworkManager-cloud-setup`, `iptables nftables`
  - `chrony`, `cloud-utils-growpart`
  - `toolbox`, `kexec-tools`, `nvme-cli`
  - `nfs-utils`, `iptables-services`, `sssd-*`, `sos`, `clevis-dracut`
  - and `recommends: true`

  It excludes `systemd-networkd` and `iptables-legacy`. — [standard/manifest.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/standard/manifest.yaml); [standard/networking-tools.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/standard/networking-tools.yaml); [standard/coreos-user-experience.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/standard/coreos-user-experience.yaml)
- **The "full" image philosophy** includes `bootc`, a kernel, systemd, NetworkManager, podman, "Filesystem tools, support for LUKS, LVM, RAID". — [Fedora bootc docs: base-images.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/base-images.adoc)

#### Fedora IoT contents

- **IoT additions** on top of minimal-plus:
  - `firewalld`, `greenboot`, `ignition`, `ignition-edge`, `fdo-client`
  - `clevis` with TPM2, `usbguard`, `iwd`, `NetworkManager-wifi`, `NetworkManager-wwan`
  - `brcmfmac-firmware`, `tmux`, `screen`
  - on aarch64: `bcm283x-firmware` and `uboot-images-armv8`

  Source: [iot/manifest.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/iot/manifest.yaml)

#### uCore additions

- **ucore-minimal adds:**
  - Podman as the container host, and Cockpit (with "the Cockpit web service run as a predefined Podman container", the `cockpit-ws` RPM not installed)
  - firewalld, QEMU and VMware guest agents
  - Docker buildx and Compose, podman-compose
  - Tailscale, WireGuard tools, tmux, Realtek 2.5G USB NIC udev rules
  - ZFS, `pv`

  Source: [projectucore.org images](https://projectucore.org/docs/images/)
- **ucore adds:** cockpit-storaged, distrobox, duperemove, full wireless firmware, mergerfs, NFS server, Performance Co-Pilot (PCP), rclone, Samba, SnapRAID, usbutils, Cockpit ZFS Manager and Sanoid/Syncoid dependencies. — [projectucore.org images](https://projectucore.org/docs/images/)
- **ucore-hci adds:** Cockpit Machines, libvirt with KVM, and `virt-install`. — [projectucore.org images](https://projectucore.org/docs/images/)
- **Script details.**
  - The minimal install script installs `bootc`, `cockpit-*`, `docker-buildx`, `docker-compose`, `firewalld`, `podman-compose`, `tailscale`, `tuned` and `wireguard-tools`.
  - It installs ZFS kmods from `akmods-zfs`.
  - It notes "uCore does not support ZFS as rootfs".
  - On x86_64 only, it adds `intel-compute-runtime`.
  - The post-install step switches firewalld to the server profile "to allow cockpit by default".

  Sources: [install-ucore-minimal.sh](https://github.com/ublue-os/ucore/blob/main/ucore/install-ucore-minimal.sh); [post-install-ucore-minimal.sh](https://github.com/ublue-os/ucore/blob/main/ucore/post-install-ucore-minimal.sh)
- **Quadlet is used for Cockpit.** uCore ships a quadlet unit at `/usr/share/containers/systemd/cockpit-ws.container`. — [uCore system_files](https://github.com/ublue-os/ucore/tree/main/ucore/system_files/minimal/usr/share/containers/systemd)
- **Defaults and packages in the `ucore` tier.** uCore ships `/etc/systemd/zram-generator.conf` and a `sysctl.conf`. The `ucore` tier installs `samba`, `snapraid`, `rclone`, `mergerfs`, `pcp-zeroconf`, `distrobox` and wireless firmware packages. — [uCore repo tree](https://github.com/ublue-os/ucore/tree/main/ucore/system_files/minimal/etc); [install-ucore.sh](https://github.com/ublue-os/ucore/blob/main/ucore/install-ucore.sh)

#### Sizes and aarch64

- **arm64 compressed sizes** on 2026-12-06:

  | Image | Size |
  |---|---|
  | FCOS stable | ~857 MB |
  | fedora-iot:45 | ~936 MB |
  | fedora-bootc:45 | ~1029 MB |
  | centos-bootc:stream10 | ~840 MB |
  | ucore-minimal:stable | ~1269 MB |
  | ucore:stable | ~1806 MB |
  | ucore-hci:stable | ~2121 MB |

  Sources: [quay.io fedora-coreos](https://quay.io/repository/fedora/fedora-coreos?tab=tags); [quay.io fedora-iot](https://quay.io/repository/fedora/fedora-iot?tab=tags); [quay.io fedora-bootc](https://quay.io/repository/fedora/fedora-bootc?tab=tags); [quay.io centos-bootc](https://quay.io/repository/centos-bootc/centos-bootc?tab=tags); [ghcr.io ucore packages](https://github.com/orgs/ublue-os/packages?repo_name=ucore)
- **uCore publishes aarch64.** All three images have arm64 in `stable`, `testing` and `lts`. The aarch64 builds run natively on `ubuntu-26.04-arm`. — [reusable-build.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/reusable-build.yml); [ghcr.io ucore](https://github.com/ublue-os/ucore/pkgs/container/ucore)

#### Pi hardware support in the Fedora docs

- **IoT reference platforms** list Raspberry Pi 4 (4B/CM4) and Raspberry Pi 3 (3B/3B+/3CM). They do not list Raspberry Pi 5. — [IoT docs: reference-platforms (pot)](https://forge.fedoraproject.org/localization-docs/iot/src/branch/main/pot/master/pages/reference-platforms.pot)
- **FCOS documents Raspberry Pi 4** (U-Boot or EDK2) only. — [provisioning-raspberry-pi4.adoc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/provisioning-raspberry-pi4.adoc)

### Inferences

- **For a podman/quadlet home server**, every base already has podman and quadlet; quadlet ships with podman. The extras are what differ:
  - firewalld: IoT and uCore
  - Cockpit, ZFS, Tailscale: uCore
  - moby: FCOS and uCore
  - greenboot: IoT

  On fedora-bootc, firewalld, Cockpit, Tailscale and greenboot are each a one-line `dnf install` in the Containerfile. ZFS is the expensive one: it needs kmods built against the exact kernel.
- **Image size matters on a Pi.** On an SD card or NVMe with daily updates, ucore/ucore-hci are 2 to 2.5 times larger than fedora-bootc or FCOS. More download, more storage, and more write wear per update.
- **Rechunking.** FCOS and uCore already arrive chunked into about 300 layers; FCOS uses `chunkah` in its Containerfile. fedora-bootc and IoT arrive in 65 layers. The repo's existing chunkah rechunk step should work on any of them, but this was not tested.

### Gaps

- I did not confirm quadlet's presence from a package file list. It is inferred from podman being present, plus uCore's quadlet file. (UNVERIFIED that every base's podman build includes the quadlet generator)
- I did not measure the installed (uncompressed) sizes.

## 6. Known caveats, and how hard kernel replacement is in a derived image (e.g. for the Raspberry Pi downstream kernel)

### Takeaway

Kernel replacement inside a derived bootc Containerfile is documented and used in production. The steps are: remove the kernel packages, install another kernel RPM, regenerate `/usr/lib/modules/$kver/initramfs.img` with dracut for the explicit kver, and run `bootc container lint`.

- **fedora-bootc / CentOS bootc** officially document managing kernels with dnf (kernel-install integration). They give a CentOS `kernel-rt` swap as an example.
- **uCore** replaces the FCOS kernel on both arm64 and x86_64. It shims out the kernel-install plugins, erases the kernel RPMs, installs cached kernel RPMs, versionlocks them, and runs dracut. This is a working recipe for an FCOS-derived image.

Caveats specific to a Pi kernel:
- It must have `CONFIG_EROFS_FS`, because composefs needs it.
- The initramfs must be named exactly `initramfs.img`.
- FCOS (and therefore uCore) deletes all aarch64 device trees from `/usr/lib/modules/*/dtb` on Fedora 45 and later.
- On uCore, swapping the kernel would invalidate uCore's prebuilt ZFS kmods.

### Cited Findings

#### Fedora bootc kernel management

- **dnf manages kernels.** "On recent images we introduced kernel-install integration which allows you to use DNF to manage kernel packages". The examples are `FROM quay.io/fedora/fedora-bootc:42` with `dnf -y downgrade kernel`, and a CentOS `kernel-rt` swap via `(echo 'remove kernel kernel-modules-core'; echo 'install kernel-rt-modules-extra kernel-rt-modules-kvm'; echo run) | dnf -y shell`, each followed by `bootc container lint`. Older images use `rpm-ostree override replace`/`remove`. — [Fedora bootc docs: building-containers.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/building-containers.adoc)
- **Base-image settings behind it.** The base image sets kernel-install `layout=ostree`, dnf5 `installonlypkgs=''` and `protect_running_kernel=False`. — [minimal/kernel-install.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/minimal/kernel-install.yaml)
- **initramfs rules.** "The initrd is generated at *build time* and included in the container image in `/usr/lib/modules/$kver/initramfs.img`". Regenerate it with `RUN set -xe; kver=$(ls /usr/lib/modules); env DRACUT_NO_XATTR=1 dracut -vf /usr/lib/modules/$kver/initramfs.img "$kver"`. "We must explicitly pass dracut the kernel version". — [Fedora bootc docs: initramfs.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/initramfs.adoc)
- **Base dracut config:** `hostonly=no`, `add_dracutmodules+=" kernel-modules dracut-systemd systemd-initrd base ostree bootc "`, plus `virtiofs` and `tpm2-tss`. — [minimal/initramfs.yaml](https://forge.fedoraproject.org/iot/base-images/src/branch/main/minimal/initramfs.yaml)
- **Two community-reported failure modes** for custom kernels:
  - A from-scratch custom-kernel image failed to boot until the initramfs was named `initramfs.img` instead of `initramfs-${kernelver}.img`. — [Fedora Discussion: custom kernel (from scratch)](https://discussion.fedoraproject.org/t/bootc-building-base-images-from-scratch-with-custom-kernel/155462)
  - Another failed at `ostree-prepare-root` because the kernel lacked `CONFIG_EROFS_FS`. — [Fedora Discussion: boot with custom kernel](https://discussion.fedoraproject.org/t/bootc-boot-with-custom-kernel/138470)
- **composefs is the default on both bases.** FCOS has had composefs "enabled by default starting in Fedora 41" (it can be disabled with `ostree.prepare-root.composefs=0`). — [FCOS docs: composefs.adoc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/composefs.adoc)
  - The Fedora bootc docs' comparison table instead lists FCOS as "legacy ostree" against bootc's "composefs". That table appears outdated. — [bootc docs: fedora-coreos.adoc](https://gitlab.com/fedora/bootc/docs/-/blob/main/modules/ROOT/pages/fedora-coreos.adoc)

#### uCore's kernel replacement on an FCOS base

- **The recipe, in order** (works on aarch64 too):
  1. Replace `/usr/lib/kernel/install.d/05-rpmostree.install` and `50-dracut.install` with `exit 0` shims.
  2. `rpm --erase kernel kernel-core kernel-modules kernel-modules-core kernel-modules-extra --nodeps`.
  3. `rm -rf /usr/lib/modules/*`.
  4. `dnf -y install` the kernel RPMs from the akmods cache.
  5. `dnf versionlock add kernel...`.
  6. On aarch64 with Fedora 45 and later, `rm -rf /usr/lib/modules/*aarch64/dtb/*`.
  7. `/usr/bin/dracut --no-hostonly --kver "$QUALIFIED_KERNEL" --reproducible -v --add ostree -f "/lib/modules/$QUALIFIED_KERNEL/initramfs.img"`, then `chmod 0600`.
  8. Install the ZFS kmods and run `depmod -a`.

  Source: [install-ucore-minimal.sh](https://github.com/ublue-os/ucore/blob/main/ucore/install-ucore-minimal.sh)
- **Shims are left on purpose.** The kernel-install shims "are left in place permanently to support downstream builds". — [install-ucore-minimal.sh](https://github.com/ublue-os/ucore/blob/main/ucore/install-ucore-minimal.sh)
- **ZFS kmods are tied to one kernel.** uCore pulls `akmods-zfs:<KERNEL_FLAVOR>-<fedora>-<kernel version>` and fails the build if the akmods image's `ostree.linux` label does not match the expected kernel. — [uCore Justfile](https://github.com/ublue-os/ucore/blob/main/ucore/Justfile); [Containerfile.in](https://github.com/ublue-os/ucore/blob/main/ucore/Containerfile.in)

#### FCOS-specific caveats

- **Device trees removed on aarch64.** FCOS on Fedora 45 and later runs `rm -vrf /usr/lib/modules/*aarch64/dtb/*`, a "Hack to avoid running out of space on aarch64" (tracker #2222). — [fedora-coreos.yaml](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/manifests/fedora-coreos.yaml)
- **Layering is discouraged.** "On Fedora CoreOS, containers are the way to install and configure any software not provided by the base operating system. The package layering mechanism … will continue to exist for use in debugging … but we strongly discourage its use." — [FCOS FAQ](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/faq.adoc)
  - The OS-extensions page also says to "prefer the usage of `podman` containers over layering software" and points to Fedora bootc for nontrivial changes. — [os-extensions.adoc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/os-extensions.adoc)
- **Differences from fedora-bootc** listed in FCOS's `coreos-bootc-delta.yaml`:
  - `/opt` and `/usr/local` are symlinks into `/var` ("fedora-bootc uses the new `root` value").
  - `/etc/machine-id` is removed: "Required by Ignition, and makes the system not compatible with Anaconda. … this … means `systemctl enable` doesn't work in a container build".

  Source: [coreos-bootc-delta.yaml](https://github.com/coreos/fedora-coreos-config/blob/testing-devel/manifests/coreos-bootc-delta.yaml)
  - **Conflicting evidence:** uCore's build uses `systemctl enable`/`disable` in its Containerfile scripts anyway. — [post-install-ucore-minimal.sh](https://github.com/ublue-os/ucore/blob/main/ucore/post-install-ucore-minimal.sh)

#### Pi-specific example (EL)

- **AlmaLinux RPi bootc image.** It builds from scratch with `bootc-base-imagectl build-rootfs` and a `kernel.yaml` that installs `raspberrypi2-kernel4`, `raspberrypi2-firmware`, `linux-firmware-raspberrypi` and `raspberrypi-sys-mods`. It adds an `ostree-finalize-staged.service.d` drop-in plus an `rpi-bootc-bootloader` helper (from kfox1111/rpi-bootc-bootloader v0.0.8). — [AlmaLinux 10-rpi Containerfile](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/10-rpi/Containerfile); [10-rpi/kernel.yaml](https://github.com/AlmaLinux/bootc-images-rpi/blob/main/10-rpi/kernel.yaml)
- **Its stated limits.** "switching the rpi to a custom image with a similar kernel to one the raw base image contained" works. Firmware updating "may need … manual steps or reimage the pi". — [AlmaLinux bootc-images-rpi README](https://github.com/AlmaLinux/bootc-images-rpi)

### Inferences

- **Kernel swap difficulty, ranked:**
  - **fedora-bootc / IoT / CentOS bootc: easiest.** It is officially supported. Remove `kernel kernel-core kernel-modules kernel-modules-core`, install the Pi kernel RPM, run dracut with the explicit kver to `/usr/lib/modules/$kver/initramfs.img`, then `bootc container lint`.
  - **FCOS: possible, but outside FCOS's intended model.** Follow uCore's recipe.
  - **uCore: possible but self-defeating.** Its ZFS kmods are built for the uCore kernel, so you would have to rebuild ZFS against the Pi kernel or give up ZFS.
- **Pi-kernel prerequisites.** The Raspberry Pi downstream kernel must be packaged as an RPM laid out under `/usr/lib/modules/$kver/` (`vmlinuz` and the modules). It must be built with EROFS and overlayfs for composefs.
- **Pi boot files are a separate problem.** The Pi firmware does not read BLS entries, so something must copy kernel, initramfs and DTBs to the firmware partition on each deployment. AlmaLinux does this with its `rpi-bootc-bootloader` hook. That is a Pi boot-chain question, covered in the separate research.
- **DTBs on FCOS-based images.** Because FCOS (and uCore) strip all aarch64 DTBs from the image on Fedora 45 and later, an FCOS-based Pi image would have to supply its own DTBs. fedora-bootc and IoT do not strip them; the IoT image even adds `bcm283x-firmware`. This argues against FCOS/uCore for a Pi.
- **Prefer presets in FCOS-derived images.** Given the machine-id caveat, use systemd preset files (`/usr/lib/systemd/system-preset/*.preset`) rather than `systemctl enable`, and test on first boot. (Inference)
- **Overall ranking for this project.** The project wants an aarch64-only, cosign-signed, possibly Pi-kernel, podman/quadlet home server, built in the same GitHub Actions/GHCR/chunkah pipeline as the existing images. The evidence ranks the bases:
  1. `quay.io/fedora/fedora-bootc:45`. Add firewalld, Cockpit, Tailscale, greenboot and the Pi kernel as needed.
  2. `quay.io/fedora/fedora-iot:45`. It already has greenboot, firewalld, Ignition and Pi 3/4 firmware, but thinner bootc docs and no default update timer.
  3. `ghcr.io/ublue-os/ucore-minimal:stable`. Only if staying on the Fedora kernel and wanting ZFS. You must handle the rpm-ostreed policy drop-in and keep Zincati disabled.
  4. FCOS directly. Not recommended for a heavily customised image.
  5. `centos-bootc:stream10`. A fallback; AlmaLinux's RPi build shows the EL route with a Pi kernel exists.

### Gaps

- I did not establish whether a Raspberry Pi downstream kernel RPM exists for Fedora 45 aarch64; AlmaLinux packages one for EL. That is in scope for the separate Pi 5 research. (UNVERIFIED)
- I did not verify whether `bootc container lint` passes with a non-Fedora kernel, or what it checks about kernels. (UNVERIFIED)
- I did not confirm whether FCOS's "systemctl enable doesn't work in a container build" caveat still applies in Fedora 45. uCore's working use of `systemctl enable rpm-ostreed-automatic.timer` suggests it may not, at least for images that are rebased onto rather than freshly installed. (UNVERIFIED)
