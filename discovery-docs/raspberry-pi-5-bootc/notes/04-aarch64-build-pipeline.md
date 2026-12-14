<!-- Research notes gathered 2026-12-06 by a research subagent (web, GitHub raw files and API, anonymous quay.io/ghcr.io registry queries). Nothing was built or run. -->

# aarch64 build pipeline for a Raspberry Pi 5 bootc image: build, rechunk, sign, publish, and a flashable disk image

Scope: what our repo (`images.json`, `Containerfile`, `Justfile`, `.github/workflows/build.yml`) needs in order to add **one aarch64-only image** next to the two x86_64 Bazzite images, and how to turn that image into a raw disk image for an SD card or NVMe drive on a Pi 5. Pi 5 kernel/firmware support and the base-image choice are covered by other notes; this note only covers build, CI and disk-image tooling.

Method: GitHub raw files for upstream workflows and Justfiles, the registry v2 APIs on quay.io and ghcr.io (curl), and docs.github.com, docs.podman.io, docs.docker.com, qemu.org, gnu.org, the Fedora wiki and the Raspberry Pi docs source on GitHub. The GitHub REST API rate limit ran out near the end, so a few commit dates are missing (flagged below). docs.fedoraproject.org was avoided because earlier notes found it blocks fetches; its sources were read on GitHub instead.

---

## 1. GitHub-hosted arm64 runners: labels, cost, size, preinstalled tools, disk clean-up, and native vs QEMU

### Takeaway
`ubuntu-26.04-arm` is a GA, free (on public repos) standard runner with the same shape as our x86 runner: 4 vCPU, 16 GB RAM, 14 GB SSD guaranteed. It ships Podman 5.7.0, Buildah 1.42.1 and Skopeo, so our `just build`/`podman push` flow runs on it unchanged. QEMU emulation on an x86 runner works but is documented as "much slower" and is experimental for disk-image building, so building natively on the arm runner is the upstream norm.

### Cited findings
**Labels and hardware (docs.github.com, read 2026-12-06)**
- Public repos: "Linux | 4 | 16 GB | 14 GB | arm64 | `ubuntu-24.04-arm`, `ubuntu-22.04-arm`, `ubuntu-26.04-arm`". The x64 row has the same 4 CPU/16 GB/14 GB with `ubuntu-latest`, `ubuntu-24.04`, `ubuntu-22.04`, `ubuntu-26.04` — [Supported runners and hardware resources](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)
- Private repos: the same arm64 labels with 2 CPU, 8 GB RAM and 14 GB SSD, which "draw from your GitHub account's included compute usage, and are then charged at the per-minute rates" — [same page](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)
- "Use of the standard GitHub-hosted runners is free and unlimited on public repositories." The page labels no arm64 runner as preview — [same page](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)
- The arm64 software lists live in `actions/runner-images` (for example `images/ubuntu/Ubuntu2404-Arm64-Readme.md`), linked from the same page — [same page](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)

**History and GA status**
- 2025-08-07: "Starting today, Linux and Windows arm64 standard hosted runners in public repositories are generally available." They are 4 vCPU, with "an image managed by Arm, LLC". Labels at the time: `ubuntu-24.04-arm`, `ubuntu-22.04-arm` — [GitHub changelog 2025-08-07](https://blog.github.com/changelog/2025-08-07-arm64-hosted-runners-for-public-repositories-are-now-generally-available/)
- 2026-09-17: "The Ubuntu 26.04 runner image for GitHub Actions is now out of public preview and fully supported for production workflows on both x64 and arm64." Use "`runs-on: ubuntu-26.04` or `runs-on: ubuntu-26.04-arm`". `ubuntu-latest` moved to 26.04 "between October 19 and November 19, 2026" — [GitHub changelog 2026-09-17](https://blog.github.com/changelog/2026-09-17-ubuntu-26-generally-available-and-latest-migration/)

**Preinstalled software on the arm images (runner-images READMEs, fetched 2026-12-06)**
- `ubuntu-26.04-arm`: Image Version 20261129.201.1, OS 26.04.1 LTS, kernel 7.0.0-1020-azure. **Buildah 1.42.1, Podman 5.7.0, Skopeo 1.21.0-dev**, Docker 29.4.2. The x64 `ubuntu-26.04` image lists the same Podman/Buildah/Skopeo versions — [Ubuntu2604-Arm64-Readme.md](https://github.com/actions/runner-images/blob/main/images/ubuntu/Ubuntu2604-Arm64-Readme.md); [Ubuntu2604-Readme.md](https://github.com/actions/runner-images/blob/main/images/ubuntu/Ubuntu2604-Readme.md)
- `ubuntu-24.04-arm` has older tools: Podman 4.9.3, Buildah 1.33.7, Skopeo 1.13.3 — [Ubuntu2404-Arm64-Readme.md](https://github.com/actions/runner-images/blob/main/images/ubuntu/Ubuntu2404-Arm64-Readme.md)
- The 26.04 arm image also carries large toolchains that clean-up actions target: Swift 6.4.3, Azure CLI, Google Cloud CLI, Firefox, several .NET SDKs and PowerShell — [Ubuntu2604-Arm64-Readme.md](https://github.com/actions/runner-images/blob/main/images/ubuntu/Ubuntu2604-Arm64-Readme.md)
- `extractions/setup-just` (same SHA we pin, `53165ef…`) runs on `ubuntu-26.04-arm` in uCore's per-arch build job — [ucore reusable-build.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/reusable-build.yml)

**`ublue-os/remove-unwanted-software` on arm**
- The SHA we pin (`695eb75…`, merged 2025-10-10, still the latest commit) is a single composite bash step. It runs `sudo swapoff -a` (commented "swapoff is required for arm, but not for x64?"), then `rm -rf` on a fixed path list: `/opt/PyPy /opt/az /opt/node/ /opt/pipx /opt/go /opt/Ruby /usr/lib/llvm-* /usr/local/julia* /usr/local/lib/android /usr/share/dotnet /usr/share/swift /usr/local/.ghcup /usr/lib/firefox /opt/google/chrome /opt/microsoft/msedge`. An optional `extra-squeeze` input adds `/usr/share/miniconda /opt/hostedtoolcache`. The action describes itself as "free 20GB -> 50GB" — [action.yml @695eb75](https://github.com/ublue-os/remove-unwanted-software/blob/695eb75bc387dbcd9685a8e72d23439d8686cba6/action.yml)
- image-template's disk workflow **skips** this action on arm64 (`if: inputs.platform != 'arm64'`) and installs podman with apt instead (`sudo apt install -y podman`) — [image-template build-disk.yml](https://github.com/ublue-os/image-template/blob/main/.github/workflows/build-disk.yml)
- Aurora's per-arch job, which targets both `ubuntu-26.04` and `ubuntu-26.04-arm`, uses `hastd/free-disk-space@v0.1.2` with `skip-if-available: "80"`, commented "Newer runners ship with ~92G of free storage, so we can propably skip cleanup most of the time." — [aurora reusable-build.yml](https://github.com/ublue-os/aurora/blob/main/.github/workflows/reusable-build.yml)
- rust-lang's clean-up script keeps separate x86-only and common path lists, and warns if x86-only paths turn up on ARM runners. It also notes "GHA has a 2nd disk mounted at /mnt that is almost empty" — [free-disk-space-linux.sh](https://github.com/rust-lang/rust/blob/main/src/ci/scripts/free-disk-space-linux.sh)

**Native vs QEMU emulation**
- Docker: "Emulation with QEMU can be much slower than native builds, especially for compute-heavy tasks like compilation and compression or decompression." "Use multiple native nodes or cross-compilation instead, if possible." Native nodes "provide better support for more complicated cases that QEMU can't handle, and also provides better performance." — [Docker multi-platform builds](https://docs.docker.com/build/building/multi-platform/)
- image-builder (the code behind bootc-image-builder): "Cross-architecture building is an experimental feature." "Cross-architecture builds are much slower than building on native hardware." — [image-builder usage doc](https://github.com/osbuild/image-builder/blob/main/doc/01-usage.md)
- coreos/custom-coreos-disk-images, which uCore uses for its metal images, sets `ARCH=$(arch)`, so it builds only for the host architecture — [custom-coreos-disk-images.sh](https://github.com/coreos/custom-coreos-disk-images/blob/main/custom-coreos-disk-images.sh)

### Inferences
- Use `ubuntu-26.04-arm`. It matches our x86 label, is GA, and has Podman 5.x. `ubuntu-24.04-arm` has Podman 4.9.3, which is older than anything the rest of our pipeline has been tested with.
- `remove-unwanted-software` should work on arm as-is: it only removes paths, missing paths are harmless with `rm -rf`, and the swapoff comment shows it was written with arm in mind. Its benefit on arm is unmeasured, though. The simplest first PR keeps the step for every matrix entry and adds a `df -h` before and after the build steps, so the first arm run shows the real headroom.
- The image-template workflow's `apt install podman` on arm is now redundant, since Podman 5.7.0 is preinstalled on `ubuntu-26.04-arm`. Don't copy it.
- Building our image under QEMU on an x86 runner would multiply build time for every `dnf` transaction, the chunkah compression and any BIB run. It also adds a qemu-user/binfmt setup step. With free native arm runners available, there is no reason to emulate.

### Gaps
- **Actual free disk on `ubuntu-26.04-arm`**: UNVERIFIED. The docs guarantee only 14 GB. The "20GB -> 50GB" figure (remove-unwanted-software) and the "~92G" figure (an Aurora comment) are unmeasured claims, and neither is clearly about arm. Whether the arm runner has the second `/mnt` disk is also unverified.
- No benchmark comparing build time for a bootc image under QEMU and on a native arm runner was found. Docker's "much slower" is qualitative.
- The 2026-01-29 changelog that brought arm64 runners to private repos, and a May 2026 changelog saying GitHub took over arm image maintenance from Arm, appeared only in search snippets. Neither was fetched. Private-repo availability is confirmed by the docs table above.

---

## 2. How upstream projects build aarch64 bootc images in GitHub Actions, and the minimal matrix change for our repo

### Takeaway
Every upstream that builds aarch64 (uCore; Aurora when it is switched on; chunkah) runs one job per architecture on a native runner, using a `runs-on:` expression keyed on an arch field. Multi-arch projects push arch-suffixed tags, then assemble and sign a manifest list in a later job. Single-arch projects (Bazzite, Aurora today) push a plain single-platform OCI manifest. For one aarch64-only image, the minimal change is a `runner` field in `images.json` plus `runs-on: ${{ matrix.runner || 'ubuntu-26.04' }}`. No manifest list is needed.

### Cited findings
**ublue-os/image-template** (last commits 2026-11-29: cosign v3.1.5, cosign-installer v4.1.4)
- `build.yml` runs only on `runs-on: ubuntu-26.04`. The image build is x86-only — [build.yml](https://github.com/ublue-os/image-template/blob/main/.github/workflows/build.yml)
- `build-disk.yml` is `workflow_dispatch`, with a `platform` choice input (`amd64` or `arm64`) and `runs-on: ${{ inputs.platform == 'amd64' && 'ubuntu-26.04' || 'ubuntu-26.04-arm' }}`. Its matrix is `disk-type: ["qcow2", "anaconda-iso"]`. It uses `osbuild/bootc-image-builder-action@8661cd38…` (main) with `builder-image: quay.io/centos-bootc/bootc-image-builder:latest` and `additional-args: --use-librepo=True`, and uploads with `actions/upload-artifact` (`compression-level: 0`) or to S3 via rclone. This is the "arm64 disk-build option" note 01 mentions: it builds disks from an already-published image; it does not build the arm image — [build-disk.yml](https://github.com/ublue-os/image-template/blob/main/.github/workflows/build-disk.yml)

**ublue-os/ucore** (Fedora CoreOS based; builds both arches today)
- `build-stable.yml` calls the reusable workflow with `arch: '["aarch64","x86_64"]'`, and the disk-image workflow with the same — [build-stable.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/build-stable.yml)
- Build job: `runs-on: ${{ matrix.arch == 'x86_64' && 'ubuntu-26.04' || matrix.arch == 'aarch64' && 'ubuntu-26.04-arm' }}`, with a matrix `arch: ${{ fromJson(inputs.arch) }}` crossed with image variants. It builds with `redhat-actions/buildah-build@…# v3.1.0`, tags each per-arch image with a `-${TAG_VERSION}-${arch}` suffix ("other tags are added to manifest later"), runs `podman push --digestfile`, and uploads `image.env` (arch, digest, ref) as an artifact — [reusable-build.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/reusable-build.yml)
- "Push and sign" job on `ubuntu-26.04`: `buildah pull --arch=…` each per-arch ref, `buildah manifest create` + `manifest add`, `podman manifest push --all`. Cosign (`sigstore/cosign-installer@881c63bd…# v4.1.4`, `cosign-release: "v3.1.6"`) signs **each member image digest** and then the **manifest digest**, all with `--new-bundle-format=false --use-signing-config=false` (the same flags our workflow uses) — [reusable-build.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/reusable-build.yml)
- Registry check: `ghcr.io/ublue-os/ucore:stable` is an OCI image index with `linux/amd64` and `linux/arm64` — registry API `GET https://ghcr.io/v2/ublue-os/ucore/manifests/stable` (anonymous token), queried 2026-12-06

**ublue-os/aurora**
- Per-arch job: `runs-on: ${{ matrix.architecture == 'x86_64' && 'ubuntu-26.04' || 'ubuntu-26.04-arm' }}`. It excludes `-dx` for aarch64 ("DX is "legacy", don't build them for arm") and rechunks with chunkah inside the per-arch job — [aurora reusable-build.yml](https://github.com/ublue-os/aurora/blob/main/.github/workflows/reusable-build.yml)
- aarch64 is currently **off** everywhere: `build-image-stable.yml`, `build-image-latest-main.yml` and `build-image-testing.yml` all have `# architecture: '["aarch64","x86_64"]'` commented out and `architecture: '["x86_64"]'` active — [stable](https://github.com/ublue-os/aurora/blob/main/.github/workflows/build-image-stable.yml); [latest-main](https://github.com/ublue-os/aurora/blob/main/.github/workflows/build-image-latest-main.yml); [testing](https://github.com/ublue-os/aurora/blob/main/.github/workflows/build-image-testing.yml)
- Registry check: `ghcr.io/ublue-os/aurora:latest` and `ghcr.io/ublue-os/bazzite:stable` are plain single-platform manifests (`content-type: application/vnd.oci.image.manifest.v1+json`, 256 layers each), not indexes — registry API queries, 2026-12-06

**ublue-os/bluefin** and **ublue-os/main**: their reusable build workflows run only on `ubuntu-26.04`/`ubuntu-latest`, with no arch matrix — [bluefin reusable-build.yml](https://github.com/ublue-os/bluefin/blob/main/.github/workflows/reusable-build.yml); [main reusable-build.yml](https://github.com/ublue-os/main/blob/main/.github/workflows/reusable-build.yml)

**coreos/chunkah** (a small multi-arch project with the same pattern): e2e jobs on `ubuntu-24.04` (amd64) and `ubuntu-24.04-arm` (arm64), then a `manifest` job that runs `podman manifest create … ${GITHUB_SHA}-arm64`, `podman manifest push --digestfile`, and `cosign sign --yes --recursive` (signs the index and its children) — [chunkah ci.yml](https://github.com/coreos/chunkah/blob/main/.github/workflows/ci.yml)

**Podman picks the host architecture by default**: `--arch` sets the arch of the built image "and that of the base image to be pulled … instead of using the architecture of the build host". `--platform` likewise defaults to "the current operating system and architecture of the host" — [podman-build(1)](https://docs.podman.io/en/latest/markdown/podman-build.1.html)

**Action and tool versions (2026-12-06)**: cosign-installer v4.1.4 (2026-11-24) is the newest; we pin v4.1.3. Cosign v3.1.6 (2026-11-25) is the newest 3.x; we pin v3.1.4. A 2.x maintenance release, v2.6.6, came out 2026-12-03 — [cosign-installer releases](https://github.com/sigstore/cosign-installer/releases); [cosign releases](https://github.com/sigstore/cosign/releases)

### Inferences
**Proposed minimal change (not applied; the repo was read-only for this task)**
1. `images.json`: add the Pi entry with one extra field, for example `"runner": "ubuntu-26.04-arm"`, and optionally `"arch": "aarch64"` for humans and for a Justfile guard. Existing entries need no change.
   ```json
   {
     "name": "<pi5-image-name>",
     "base": "<arm64-capable bootc base, chosen in the base-image notes>",
     "variant": "<pi5-variant>",
     "runner": "ubuntu-26.04-arm",
     "arch": "aarch64",
     "description": "..."
   }
   ```
2. `.github/workflows/build.yml`, `build_push` job: change `runs-on: ubuntu-26.04` to `runs-on: ${{ matrix.runner || 'ubuntu-26.04' }}`. The `matrix` job that reads `images.json` can stay on x86. Entries come in through `include: ${{ fromJSON(...) }}`, so a missing `runner` key evaluates empty and falls back to x86. The `&& … ||` expression form is how image-template, uCore and Aurora pick runners.
3. Every other step can stay as it is:
   - `actions/checkout` and `docker/login-action` are JS actions.
   - `setup-just` already runs on arm in uCore.
   - `podman build`/`push` use the preinstalled Podman 5.7.0.
   - `cosign-installer` maps `runner.arch` ARM64 to `cosign-linux-arm64` (section 3).
   - The pinned chunkah digest is a multi-arch index (section 3).
   - `podman build` pulls the arm64 variant of a multi-arch base on its own (podman-build docs).
4. Tags: keep the same tag scheme (`latest`, `latest-<date>`, …) with no `-aarch64` suffix. No other architecture publishes under that image name, so no index is needed. This matches how Bazzite and Aurora publish single-arch images. A manifest list (the uCore/chunkah pattern) only becomes worth it if the same image name ever needs x86_64 as well.
5. Signing: unchanged. `podman push --digestfile` gives the single manifest's digest, and `cosign sign … @${DIGEST}` signs it, as for the x86 images.
6. Optional guard in `just build`: if the entry's `arch` differs from `uname -m`, fail with a clear message. Otherwise a local `just build <pi image>` on an x86 laptop would quietly try to pull an x86 base, or fail unclearly.
7. `Containerfile`: no arch-specific change for the pipeline itself. `build_files/build.sh` and the variant/feature scripts must not assume Bazzite or x86 (for example Bazzite-only COPRs, akmods and NVIDIA), but that belongs to the variant design, not CI.
8. Optional bumps seen while checking: cosign-installer v4.1.3 → v4.1.4 and cosign v3.1.4 → v3.1.6, as uCore and image-template already use.

### Gaps
- `${{ matrix.runner || 'ubuntu-26.04' }}` follows GitHub's documented `||` expression semantics. I didn't fetch the expressions doc page; the pattern comes from the upstream workflows above.
- No upstream Universal Blue image is aarch64-only. uCore is multi-arch, and Aurora has aarch64 turned off. So there is no direct precedent for a single-arch arm image in a mixed matrix, but nothing found suggests a problem.

---

## 3. chunkah and cosign on aarch64

### Takeaway
The chunkah digest we pin (v0.7.1, `sha256:71e5934…`) is an OCI index with **amd64 and arm64** images, and chunkah's own CI runs its e2e tests on an arm64 runner. The same `just rechunk` and the same `cosign verify` of that index digest work on `ubuntu-26.04-arm`. cosign-installer supports Linux ARM64 natively. Signing a single-arch image needs no special handling.

### Cited findings
- quay.io tag list: `v0.7.1` and `latest` both point to `sha256:71e593421c5de7dcc7c8c5c50e98d3bac572055a76f399f61a491d123c20a523` (the digest in our Justfile), with `is_manifest_list: true`, last modified 2026-10-15 — [quay.io API tag list](https://quay.io/api/v1/repository/coreos/chunkah/tag/?onlyActiveTags=true)
- Manifest for that digest: `application/vnd.oci.image.index.v1+json` with children `linux/amd64` (`sha256:a2c6ef1c…`) and `linux/arm64` (`sha256:7e4cf9a2…`). Every tag from v0.2.0 on is a manifest list; v0.1.x were single-arch — registry API `GET https://quay.io/v2/coreos/chunkah/manifests/sha256:71e5934…`, queried 2026-12-06
- Newest chunkah release is still v0.7.1 (2026-10-05) — [chunkah releases](https://github.com/coreos/chunkah/releases)
- chunkah CI runs "e2e-tests (fedora, arm64)" on `runner: ubuntu-24.04-arm` and pushes per-arch images, then a manifest that is signed with `cosign sign --yes --recursive` — [chunkah ci.yml](https://github.com/coreos/chunkah/blob/main/.github/workflows/ci.yml)
- Aurora's per-arch job, which also targets `ubuntu-26.04-arm`, rechunks with chunkah inside the per-arch job — [aurora reusable-build.yml](https://github.com/ublue-os/aurora/blob/main/.github/workflows/reusable-build.yml)
- cosign-installer `action.yml` passes `runner_arch: ${{ runner.arch }}` and maps `ARM64|arm64` to the `cosign-linux-arm64` bootstrap binary, checked against a pinned SHA-256 (`bootstrap_linux_arm64_sha`) — [cosign-installer action.yml](https://github.com/sigstore/cosign-installer/blob/main/action.yml)
- Signing pattern for per-arch digests: uCore signs each member image as `cosign sign -y --key env://COSIGN_PRIVATE_KEY --new-bundle-format=false --use-signing-config=false "${IMAGE_REF}@${IMAGE_DIGEST}"` — [ucore reusable-build.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/reusable-build.yml)
- bootc-image-builder, needed for disks in section 4, is multi-arch too: `quay.io/centos-bootc/bootc-image-builder:latest` is a manifest list for amd64, arm64, s390x and ppc64le (attestations dated 2026-11-24). `ghcr.io/osbuild/image-builder-cli:latest` is an OCI index with `linux/amd64` and `linux/arm64` — registry API queries, 2026-12-06

### Inferences
- With the index digest pinned, `podman run …@sha256:71e5934…` on the arm runner resolves to the arm64 child. Our existing `cosign verify --certificate-identity-regexp '^https://github\.com/coreos/chunkah/' "$(just --evaluate chunkah_image)"` checks the signature on the index digest, which is the same object on both arches, so the rechunk step needs no change.
- chunkah's disk warning (it makes "a complete copy of the image") applies equally on arm. That is another reason for the `df -h` check in section 1.
- A single-arch image signed by digest is what we already do for the x86 images, since Bazzite is single-arch too. Nothing changes for the arm image.

### Gaps
- I found no explicit statement in chunkah's README about arm64 support. The evidence is the multi-arch index plus the arm64 e2e job. UNVERIFIED for very large images (chunkah's arm64 CI uses test fixtures, not a multi-GB desktop image).
- I didn't confirm whether chunkah's quay.io images are signed by the same CI identity as the ghcr.io ones its CI pushes. Our existing verify passes on x86 against the quay digest, so the identity regexp evidently matches. Nothing suggests arm would differ.

---

## 4. Turning the aarch64 image into a flashable disk for a Pi 5: bootc-image-builder/image-builder, partition layout, Pi 5 boot needs, customization, and alternatives

### Takeaway
bootc-image-builder (BIB, now a compatibility front-end of `osbuild/image-builder`) builds aarch64 `raw` images natively on an arm runner. Cross-arch builds are possible but experimental and much slower. The default aarch64 bootc layout is **GPT: p1 ESP vfat 501 MiB "EFI-SYSTEM", p2 /boot 1 GiB, p3 root**. The Pi 5 EEPROM bootloader can read that: it reads GPT and boots the first FAT partition that holds a `config.txt`. But nothing in the bootc flow puts `config.txt`, DTBs, U-Boot or EDK2 firmware at the ESP root: **bootupd only manages `ESP/EFI/`**, and the upstream PRs that would change this are still open. So a Pi 5 disk image needs either a post-processing step that writes the Pi boot files into the ESP of the BIB raw image, or a fully custom `bootc install to-filesystem` flow. Fedora IoT's and FCOS's Pi 4 images work the same way (section 5).

### Cited findings
**State of bootc-image-builder**
- The `osbuild/bootc-image-builder` repo now only holds "build configs" for the container. "The sources for bootc-image-builder are now located in the osbuild/image-builder repository" — [osbuild/bootc-image-builder README](https://github.com/osbuild/bootc-image-builder)
- "`image-builder` is a multicall binary: when invoked as `bootc-image-builder`, it exposes a compatibility layer." "The compatibility container is provided as transition path, and the goal is to eventually retire it. New and existing workflows should use `image-builder` directly", either installed on the host or via `ghcr.io/osbuild/image-builder-cli` — [image-builder bootc-image-builder/README.md](https://github.com/osbuild/image-builder/blob/main/bootc-image-builder/README.md)
- Migration mapping: `--target-arch ARCH` → `--arch ARCH`; `--type TYPE` → positional type; `--rootfs` → `--bootc-default-fs`; the implicit `/config.toml` → `--blueprint`; `--use-librepo` has "no public equivalent" ("uses librepo by default"); `--chown` has no direct equivalent. "Most disk image type names are unchanged: `qcow2`, `raw`, …". "The old `anaconda-iso`/`iso` image types from `bootc-image-builder` are legacy and are not supported by `image-builder`" (use `generic-iso`) — [migration guide](https://github.com/osbuild/image-builder/blob/main/doc/20-advanced/20-bootc/50-migration.md)
- Cross-arch: "Cross-architecture building is an experimental feature." "Cross-architecture builds are much slower than building on native hardware." — [image-builder usage](https://github.com/osbuild/image-builder/blob/main/doc/01-usage.md)
- A native aarch64 BIB run in CI is upstream practice: image-template's `build-disk.yml` runs `osbuild/bootc-image-builder-action` on `ubuntu-26.04-arm` when `platform: arm64` is chosen. The action's inputs include `config-file`, `image`, `builder-image`, `additional-args`, `chown`, `rootfs` and `types`, and it outputs `raw-output-path` and `raw-output-checksum` — [build-disk.yml](https://github.com/ublue-os/image-template/blob/main/.github/workflows/build-disk.yml); [bootc-image-builder-action action.yml](https://github.com/osbuild/bootc-image-builder-action/blob/main/action.yml)

**Default aarch64 layout for bootc `raw`** (`data/distrodefs/bootc-generic/imagetypes.yaml`)
- `default_bootc_partition_table` → `aarch64: type: "gpt"` with three partitions:
  - ESP: `size: "501 MiB"`, type `C12A7328-…`, `vfat`, mountpoint `/boot/efi`, label `EFI-SYSTEM`, `fstab_options: "umask=0077,shortname=winnt"`.
  - `/boot`: `size: "1 GiB"`, label `boot`, `fstab_options: "ro"`.
  - root: `size: "2 GiB"`, label `root`.
  
  x86_64 also gets a 1 MiB BIOS boot partition first; aarch64 does not. Image type `"raw"` has `filename: "disk.raw"` and `default_size: "10 GiB"` — [bootc-generic imagetypes.yaml](https://github.com/osbuild/image-builder/blob/main/data/distrodefs/bootc-generic/imagetypes.yaml)
- Blueprint options for bootc disk types: `customizations.bootloader`, `.directories`, `.disk`, `.files`, `.group`, `.ignition`, `.kernel.append`, `.user`, `.sshd` — [same file](https://github.com/osbuild/image-builder/blob/main/data/distrodefs/bootc-generic/imagetypes.yaml)

**Customizing the layout from inside the image (`disk.yaml`)**
- "`image-builder` will use several files … from the container filesystem if they exist … in the `/usr/lib/image-builder/bootc` directory" (the legacy path `/usr/lib/bootc-image-builder` is used only if the new directory doesn't exist). `disk.yaml` there, "If present … will replace the base partition tables that `image-builder` uses during build." — [Sources of configuration](https://github.com/osbuild/image-builder/blob/main/doc/20-advanced/20-bootc/05-sources-of-configuration.md)
- `partition_table.type` "can be `gpt` or `dos`". Partitions take `size`, `type` (GPT UUID or DOS ID), `bootable`, `label`, `attrs`, and `payload_type` `filesystem`/`btrfs`/… (LVM and LUKS "currently do not work with bootable containers"). vfat accepts `mkfs_options.geometry`. A table-level `size` and `policy.grow_root_to_fill_disk` (default true) are also available — [same doc](https://github.com/osbuild/image-builder/blob/main/doc/20-advanced/20-bootc/05-sources-of-configuration.md)
- The doc's examples include a 1 MiB BIOS boot partition with the warning "The BIOS boot partition is currently required by `bootupd`" (coreos/bootupd#1067). The built-in aarch64 default above omits it — [same doc](https://github.com/osbuild/image-builder/blob/main/doc/20-advanced/20-bootc/05-sources-of-configuration.md)
- The image can also ship `blueprint.toml`/`blueprint.json` defaults, "deployment variants", and an `extras.yaml` that exports single partitions (for example `--with-extra partition:boot`) as separate files — [same doc](https://github.com/osbuild/image-builder/blob/main/doc/20-advanced/20-bootc/05-sources-of-configuration.md)

**Who fills the ESP: bootupd, and its Pi gap**
- bootupd issue #651 (closed 2025-05-28 as **duplicate**): "Raspberry Pi requires a bunch of files to be available in the root of the ESP partition … the firmware, uboot, device trees … `bootupd` currently only manages the `/boot/efi/EFI` directory, so there's no way to put these files under `/boot/efi` without any kind of post-processing run after `bootupd backend install`." Its Fedora Server example ESP lists `bcm2712-rpi-5-b.dtb`, `bcm2712d0-rpi-5-b.dtb`, `bcm2712-rpi-cm5-*.dtb`, `config.txt`, `rpi-u-boot.bin`, `overlays/` and `start4*.elf` — [bootupd #651](https://github.com/coreos/bootupd/issues/651)
- PR #935 "extend-payload-to-esp" (open since 2025-05-27, last updated 2026-03-23, not merged) aims "To support raspberry pi 4, which works well for rpm-ostree, but [not] in bootc" through `RUN bootupctl backend extend-payload-to-esp /usr/share/uboot/rpi_arm64`, staging files under `/usr/lib/efi/firmware/{name}/{version}/EFI/` — [bootupd #935](https://github.com/coreos/bootupd/pull/935)
- PR #1073 "efi: Support managing non-EFI components at the ESP root" (opened 2026-03-22, open, not merged): "Platforms like the Raspberry Pi place firmware blobs (device-tree files, GPU firmware, config.txt) directly at the ESP root. But currently, `bootupd` can only manage the files in the `EFI` sub-directory." It was tested on a Pi 4 with FCOS 43 — [bootupd #1073](https://github.com/coreos/bootupd/pull/1073)
- Issue #959 (open) asks for a way to select board firmware "when called by `bootc install` (directly or via `bootc-image-builder` with a new option)" — [bootupd #959](https://github.com/coreos/bootupd/issues/959)
- None of the bootupd v0.2.36–v0.4.1 release notes (2026-08-04 to 2026-12-04) mention Pi/ESP-root support. v0.4.0 adds fwupd capsule syncing — [bootupd releases](https://github.com/coreos/bootupd/releases)

**What the Pi 5 boot ROM/EEPROM needs from the disk** (Raspberry Pi docs source)
- "Partition numbers start at `1`. Specifying partition `0` instructs the bootloader to pick the default partition, which resolves to the first bootable FAT partition (normally partition 1)." "Bootable partitions must be formatted as FAT12, FAT16, or FAT32 and contain a `start.elf` file (or a `config.txt` file on Raspberry Pi 5)" — [autoboot.adoc](https://github.com/raspberrypi/documentation/blob/master/documentation/asciidoc/computers/config_txt/autoboot.adoc)
- Pi 5 differences: "Instead of loading `start.elf`, the firmware loads the Linux kernel. Effectively, the bootloader has an embedded version of `start.elf`." Also, USB boot is off by default on a 3A supply unless `usb_max_current_enable=1` is set in `config.txt` — [bootflow-eeprom.adoc](https://github.com/raspberrypi/documentation/blob/master/documentation/asciidoc/computers/raspberry-pi/bootflow-eeprom.adoc)
- The Pi 5 bootloader handles GPT. The 2712 release notes include "Verify the GPT header CRC" and a fix for small FAT32 volumes "when the partition type did not identify the file-system (GPT or FAT16 MBR types)". The default release was promoted on 2026-12-02 — [firmware-2712 release notes](https://github.com/raspberrypi/rpi-eeprom/blob/master/firmware-2712/release-notes.md)
- The older Pi 4 bootloader added "support for GPT FAT16" on 2021-10-04 (FCOS's FAT16 ESP needed it) — [firmware-2711 release notes](https://github.com/raspberrypi/rpi-eeprom/blob/master/firmware-2711/release-notes.md); [FCOS RPi4 doc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/provisioning-raspberry-pi4.adoc)
- NVMe boot on Pi 5 uses the M.2 HAT+; the docs' example layout is p1 FAT (`/boot/firmware`) + p2 ext4 — [boot-nvme.adoc](https://github.com/raspberrypi/documentation/blob/master/documentation/asciidoc/computers/raspberry-pi/boot-nvme.adoc)

**Alternatives to BIB**
- `bootc install to-disk`: "This command must be invoked inside of the container, which will be installed. The container must be run in `--privileged` mode." "The installer creates a GPT partition table". The ESP is "at least 512 MiB"; a separate `/boot` is "only created when using LUKS encryption"; "use `install to-filesystem` if you need precise control over the partition layout". Flags include `--via-loopback` ("Instead of targeting a block device, write to a file via loopback"), `--generic-image`, `--filesystem`, `--bootloader` (`grub`, `grub-cc`, `systemd`, `ukiboot`, `none`) and `--composefs-backend` — [bootc-install-to-disk(8)](https://github.com/bootc-dev/bootc/blob/main/docs/src/man/bootc-install-to-disk.8.md)
- coreos/custom-coreos-disk-images builds FCOS/RHCOS-derived disk images with osbuild (`dnf install osbuild osbuild-tools osbuild-ostree …`), with platforms including `metal`, `metal4k`, `qemu` and `live`. uCore runs it in a privileged `fedora:latest` container on `ubuntu-26.04-arm` with `--platforms "qemu,metal,live"` and `--metal-image-size` 4096–6144 (MB), then zstd-compresses and uploads `…-metal.aarch64.raw.zst` as a 1-day artifact. It only applies to CoreOS-based images (`--osname fedora-coreos`) — [custom-coreos-disk-images README](https://github.com/coreos/custom-coreos-disk-images/blob/main/README.md); [ucore Justfile](https://github.com/ublue-os/ucore/blob/main/ucore/Justfile); [ucore build-disk-images.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/build-disk-images.yml)
- Fedora `arm-image-installer` (writes a Fedora raw.xz to media and installs U-Boot for a `--target` board): `SUPPORTED-BOARDS` lists only "rpi02w rpi3 rpi4" under "Other Devices", and `boards.d/rpi5` doesn't exist. Its ostree handling is keyed on the image filename containing "IoT" and a hard-coded stateroot path `/ostree/deploy/fedora-iot/` — [SUPPORTED-BOARDS](https://github.com/fedora-arm/arm-image-installer/blob/main/SUPPORTED-BOARDS); [arm-image-installer script](https://github.com/fedora-arm/arm-image-installer/blob/main/arm-image-installer)
- Writing files into the FAT partition of a disk image without mounting: mtools "You can also supply an offset within the image file by including `@@`offset into the file name", for example `mcopy -i my-image-file.bin@@1M ::file1 ::file2 .` — [GNU mtools manual](https://www.gnu.org/software/mtools/manual/mtools.html)

**First-boot root growth (relevant to flashing a small raw image onto a large card or NVMe)**
- The Fedora bootc fallback unit `bootc-generic-growpart.service` has `ConditionVirtualization=vm`, commented "For now we skip bare metal cases", and `ConditionPathExists=/usr/bin/growpart` — [unit file from a Fedora IoT 41 compose](https://kojipkgs.fedoraproject.org/compose/iot/latest-Fedora-IoT-41/work/ostree-container-2/config_repo/tier-1/bootc-generic-growpart.service). The 2024–25 copy may differ from what the chosen 2026 base ships.

### Inferences
**What a BIB raw image for the Pi 5 looks like out of the box**
- Partition 1 is a FAT ESP containing only `EFI/` (shim and GRUB put there by bootupd). With no `config.txt`, the Pi 5 EEPROM won't classify it as bootable, so the stock BIB raw image **won't boot on a Pi 5 as-is**.
- The workable model is the one Fedora uses on the Pi 4: Pi EEPROM → `config.txt` → a UEFI-capable payload in the ESP (U-Boot `rpi-u-boot.bin` or an EDK2 UEFI build) → `EFI/BOOT/BOOTAA64.EFI`/shim → GRUB → bootc's BLS entries on `/boot`. Whether U-Boot or EDK2 boots a Pi 5 well is a firmware question for the other notes.
- Booting the kernel straight from the FAT partition (the Raspberry Pi OS model) fits bootc poorly. bootc puts kernels and initramfs on `/boot` and writes BLS entries for GRUB, so every `bootc upgrade` would need a hook that copies the new kernel/initramfs/DTB to the ESP and rewrites `config.txt`/`cmdline.txt`.

**Recommended disk-image pipeline (CI, on `ubuntu-26.04-arm`, after the image is published and signed)**
1. Run BIB natively: either the `osbuild/bootc-image-builder-action` that image-template already uses, or `sudo podman run --privileged … quay.io/centos-bootc/bootc-image-builder:latest --type raw <ghcr ref>`.
   - Our `_build-bib` recipe uses `podman run -it` and interactive prompts (`_disk-config`), so it is not CI-ready as written. A non-interactive recipe or the action is needed.
   - Plan the move to `image-builder build --bootc-ref … raw` (`ghcr.io/osbuild/image-builder-cli`, multi-arch). The compat container is slated for retirement, and its `iso` type, which our `build-iso` recipe uses, is legacy.
2. Optionally ship `/usr/lib/image-builder/bootc/disk.yaml` in the Pi image to set the layout: ESP first (vfat; size it for whichever firmware payload is chosen), `/boot`, then root. Choose `gpt` (fine for the Pi 5 EEPROM) or `dos` if needed. Set a realistic total `size` rather than our x86 `disk.toml`'s `minsize = "50 GiB"`, which would make a 50 GiB sparse raw file.
3. Post-process the raw image's ESP to add the Pi boot files (`config.txt`, Pi 5 DTBs/overlays, and the U-Boot or EDK2 payload). Rootless: `mcopy -s -i disk.raw@@<ESP byte offset> <files> ::`, with the offset read from `sfdisk -J disk.raw`. Or with root: `losetup -P` and mount. The files themselves should come from RPMs or files inside the image, for example `/usr/share/uboot/rpi_arm64/u-boot.bin` and the `bcm2712-*.dtb` that Fedora ships. That way they match the image's kernel.
4. Compress (`xz` or `zstd`), write a `.sha256`, and publish as a workflow artifact or release asset. Never publish a raw image that has a baked-in password; our qcow2 flow's user customization must not be copied here.

**Updates and first boot**
- Because bootupd doesn't manage the ESP root (PRs #935 and #1073 are unmerged), files copied in step 3 are **not updated by `bootc upgrade`**. If they must track the image, add a small systemd oneshot in the image that syncs them from `/usr` to `/boot/efi` (UNVERIFIED design), or revisit once bootupd #1073 or #935 lands.
- Root won't auto-grow on bare metal with the stock fallback unit (VM-only). The image needs its own first-boot grow logic (for example a growpart/`systemd-repart` unit, UNVERIFIED), or the raw image must be built at the target media size.

**Alternatives ranked for our case**
- (a) BIB/image-builder `raw` + ESP post-processing. Most reuse of existing tooling, and upstream-supported on arm runners.
- (b) `bootc install to-disk --via-loopback --generic-image` inside the image on the arm runner. Produces a similar GPT + ESP + root layout (no separate `/boot`) and needs the same post-processing; there is no config file for the layout.
- (c) `bootc install to-filesystem` onto a hand-partitioned loop device (for example MBR, FAT boot + root). Full control, more custom script to maintain.
- (d) custom-coreos-disk-images. Only if the base is FCOS/uCore-derived.
- (e) arm-image-installer. Not suitable: no Pi 5 target, and it assumes Fedora IoT's stateroot.

### Gaps
- Whether `customizations.files`/`.directories` in a BIB blueprint may write under `/boot/efi`. Their path allow-list was not checked; UNVERIFIED. If they may, step 3 could move into BIB.
- What `customizations.bootloader` does for bootc images: not checked.
- Whether BIB's default ESP filesystem is FAT16 or FAT32 at 501 MiB, and whether the current Pi 5 EEPROM accepts it: the 2712 notes mention FAT16/FAT32 detection fixes, so probably fine, but UNVERIFIED on hardware.
- Exact `podman run` invocation for `bootc install to-disk --via-loopback` (mounts, `--pid=host`, and so on): only the flags were verified from the man page.
- GitHub artifact and release-asset size limits for a compressed multi-GB raw image: not checked.
- Whether `podman run -it` fails or only warns without a TTY in Actions: UNVERIFIED. I'd avoid `-it` in CI either way.

---

## 5. Fedora IoT and Fedora CoreOS on the Raspberry Pi 4: the model for a Pi 5 image

### Takeaway
Neither project ships a Pi-specific bootc image. **Fedora IoT** builds its aarch64 raw image with osbuild (`iot-raw-xz`), which copies the Pi firmware, all Pi DTBs (including the Pi 5's `bcm2712-*`), `config.txt` and U-Boot (`rpi-u-boot.bin`) into the ESP via `boot_files`. **Fedora CoreOS** ships a generic aarch64 metal image (GPT, ESP labeled `EFI-SYSTEM`) and its docs have the user copy U-Boot + Pi firmware, or the pftf EDK2 UEFI firmware, into the ESP after `coreos-installer install`. Both document only the Pi 4. The bootc image type in osbuild has no `boot_files` hook, which is why a bootc Pi image needs the post-processing in section 4.

### Cited findings
**Fedora IoT (osbuild/image-builder `data/distrodefs/fedora/imagetypes.yaml`)**
- `"iot-raw-xz"` (aliases `iot-raw-image`, `fedora-iot-raw-image`): `filename: "image.raw.xz"`, `default_size: "6 GiB"`, `image_func: "ostree_disk"`, `ignition_platform: "metal"`. Its aarch64 platform has `image_format: "raw"` and `boot_files: *ostree_boot_files_for_rpi` — [fedora imagetypes.yaml](https://github.com/osbuild/image-builder/blob/main/data/distrodefs/fedora/imagetypes.yaml)
- `ostree_boot_files_for_rpi` copies from `/usr/lib/ostree-boot/efi/` into `/boot/efi/`:
  - DTBs `bcm2710-*`, `bcm2711-rpi-4-b/400/cm4/cm4s`, and the Pi 5 family `bcm2712-rpi-5-b.dtb`, `bcm2712-rpi-500.dtb`, `bcm2712-d-rpi-5-b.dtb`, `bcm2712d0-rpi-5-b.dtb` and `bcm2712-rpi-cm5*`;
  - `bootcode.bin`, `config.txt`, `fixup*.dat`, `start*.elf` and `overlays`;
  - and `/usr/share/uboot/rpi_arm64/u-boot.bin` → `/boot/efi/rpi-u-boot.bin`.
  
  — [same file](https://github.com/osbuild/image-builder/blob/main/data/distrodefs/fedora/imagetypes.yaml)
- The aarch64 installer platform package set includes `arm-image-installer`, `uboot-images-armv8`, `uboot-tools`, `bcm2711-firmware`, `bcm2835-firmware` and `bcm283x-firmware`. Package-based `minimal-raw-xz` for aarch64 adds `bcm283x-firmware` and `uboot-images-armv8` and copies U-Boot to `/boot/efi/rpi-u-boot.bin` — [same file](https://github.com/osbuild/image-builder/blob/main/data/distrodefs/fedora/imagetypes.yaml)
- The osbuild `osbuild/images` repo now redirects to `osbuild/image-builder` (GitHub API repository id 653615714 resolves to `osbuild/image-builder`) — GitHub API, queried 2026-12-06
- bootupd PR #935 cites a Fedora IoT discussion of the Pi 4 on bootc ("rpi4 -usecase: fedora-iot/iot-distro#82") — [bootupd #935](https://github.com/coreos/bootupd/pull/935)

**Fedora CoreOS (docs source, last updated 2026-01-02)**
- "Fedora CoreOS produces 64-bit ARM (`aarch64`) artifacts. These images can be used as the Operating System for the Raspberry Pi 4." There are two boot options: U-Boot or EDK2 — [provisioning-raspberry-pi4.adoc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/provisioning-raspberry-pi4.adoc)
- U-Boot path:
  1. `dnf download --resolve --releasever=$RELEASE --forcearch=aarch64 … uboot-images-armv8 bcm283x-firmware bcm283x-overlays`, extract with `rpm2cpio`, and move `usr/share/uboot/rpi_arm64/u-boot.bin` to `boot/efi/rpi-u-boot.bin`.
  2. `coreos-installer install -a aarch64 -s $STREAM -i config.ign $FCOSDISK`.
  3. Mount the partition with label `EFI-SYSTEM` and `rsync … --ignore-existing --chown 0:0` the files in.
  
  — [same doc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/provisioning-raspberry-pi4.adoc)
- EDK2 path: "pftf/RPi4" UEFI firmware `v1.50`, either on a separate firmware disk or unzipped into the FCOS ESP ("combined disk mode"). ACPI is the default, and DeviceTree mode is needed for GPIO/HATs — [same doc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/provisioning-raspberry-pi4.adoc)
- FCOS's ESP is FAT16, and the docs ask for an up-to-date EEPROM because older ones "had problems reading a FAT16 EFI partition" — [same doc](https://github.com/coreos/fedora-coreos-docs/blob/main/modules/ROOT/pages/provisioning-raspberry-pi4.adoc)

**uCore (FCOS-based Universal Blue)** produces `metal` raw images for aarch64 on `ubuntu-26.04-arm` via custom-coreos-disk-images (osbuild), as described in section 4. These are generic metal images, not Pi-specific — [ucore build-disk-images.yml](https://github.com/ublue-os/ucore/blob/main/.github/workflows/build-disk-images.yml)

### Inferences
- The Fedora IoT `boot_files` list is the clearest checklist of what has to land at the ESP root for a Fedora-kernel Pi image. The Pi 5 entries (`bcm2712*.dtb`, `config.txt`, U-Boot) are a subset; the `start*.elf`/`fixup*.dat`/`bootcode.bin` files are for older Pis, since the Pi 5 embeds `start.elf` in its EEPROM.
- Our CI post-processing step (section 4) is the bootc equivalent of IoT's `boot_files` and FCOS's manual `rsync`. Copying from files inside the published image (for example by extracting them from the container with `podman create`/`podman cp`) keeps them in sync with the image's kernel and DTBs.
- FCOS has the same updates gap: bootupd doesn't update ESP-root files there either (bootupd #651/#1073 discuss exactly this). Both upstream models are effectively "firmware set at install time".

### Gaps
- Whether Fedora's `uboot-images-armv8` `rpi_arm64` build and its `config.txt` actually boot a Pi 5 is not established here; it belongs to the firmware/kernel notes.
- The Fedora IoT bootc Pi plan (fedora-iot/iot-distro#82) was not read; it was only referenced from bootupd #935.
- Which tool builds the official FCOS metal images (coreos-assembler with osbuild): not verified from FCOS sources in this pass.

---

## 6. Testing an aarch64 bootc image without Pi hardware

### Takeaway
An x86_64 host can boot the aarch64 image in a full-emulation (TCG) VM with `qemu-system-aarch64` and the `edk2-aarch64` UEFI firmware, through virt-manager or `virt-install --arch aarch64`. This tests the generic UEFI/GRUB/bootc path, not the Pi firmware path, since QEMU has no Pi 5 machine. Expect it to be slow; no published numbers were found.

### Cited findings
- Fedora QA: "Install qemu-system-aarch64 and EDK2 for AArch64: `sudo dnf install qemu-system-aarch64 edk2-aarch64`". "virt-install should do the correct thing when you specify --arch aarch64." In virt-manager: "On the first page, under 'Architecture Options' select 'aarch64'"; the `virt` machine type is chosen automatically — [QA:Testcase Virt AArch64 on x86](https://fedoraproject.org/wiki/QA:Testcase_Virt_AArch64_on_x86)
- Red Hat blog (Jakub Guzik, 2022-09-20): "Because this is an emulation, you can't expect high performance." `edk2-aarch64` provides `QEMU_EFI.fd`, and the example uses `virt-install --arch aarch64 --import` — [Deploy an ARM64 Fedora VM on your PC](https://www.redhat.com/en/blog/vm-arm64-fedora)
- QEMU's Raspberry Pi machines are `raspi0`, `raspi1ap`, `raspi2b`, `raspi3ap`, `raspi3b` and `raspi4b`. No Pi 5/BCM2712 machine exists — [QEMU Raspberry Pi boards](https://www.qemu.org/docs/master/system/arm/raspi.html)
- BIB can only build the aarch64 qcow2 for such a test natively or with the experimental, "much slower" cross-arch mode — [image-builder usage](https://github.com/osbuild/image-builder/blob/main/doc/01-usage.md)

### Inferences
- Practical loop: have CI on `ubuntu-26.04-arm` build an aarch64 `qcow2` alongside the `raw`, download it, and boot it locally under TCG. That avoids cross-arch BIB runs on the laptop.
- Our `just vm` recipe assumes KVM and `--cpu host-passthrough`. An aarch64 variant would need `--arch aarch64`, no host-passthrough (`--cpu` left to QEMU's emulated default, for example `cortex-a57`/`max`), UEFI from `edk2-aarch64`, and probably no virgl. UNVERIFIED; not tried.
- This needs host packages that may not be installed (`qemu-system-aarch64`, `edk2-aarch64`). Installing them needs the user's go-ahead.
- What a VM test can and can't catch:
  - It can check that the image boots, systemd units, users/SSH, `bootc status`/`bootc upgrade`, and that the image is otherwise sound.
  - It can't check `config.txt`, U-Boot/EDK2 on the Pi 5, Pi DTBs, the PCIe/NVMe HAT, or USB-boot power limits. Those need the real board.

### Gaps
- No measured TCG slowdown for an aarch64 Fedora or bootc guest on a modern x86 host was found. Speed is described only qualitatively.
- QEMU's `raspi4b` machine wasn't evaluated as a stand-in for the Pi firmware path; its feature gaps (no PWM, MSI caveats) are listed in the QEMU doc above.
