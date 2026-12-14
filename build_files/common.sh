#!/bin/bash
# Shared layer applied to every image: image identity and signature policy.

set -xeuo pipefail

# --- Image identity ---------------------------------------------------------
# Bazzite's tooling (ujust, brh rebase helpers) reads image-info.json. Point it
# at this image, but keep "base-image-name" (kinoite) so Bazzite's KDE-specific
# branches keep working. Bazzite's scripts also look for "nvidia" and "deck" in "image-name".
# Plain Fedora bases (the server images) don't have this file.
IMAGE_INFO=/usr/share/ublue-os/image-info.json
if [[ -f "${IMAGE_INFO}" ]]; then
	IMAGE_REF="ostree-image-signed:docker://ghcr.io/${IMAGE_VENDOR}/${IMAGE_REPO}/${IMAGE_NAME}"
	info=$(jq --arg name "${IMAGE_NAME}" --arg vendor "${IMAGE_VENDOR}" --arg ref "${IMAGE_REF}" \
		'."image-name" = $name | ."image-vendor" = $vendor | ."image-ref" = $ref' "${IMAGE_INFO}")
	printf '%s\n' "${info}" >"${IMAGE_INFO}"
fi

# --- Signature policy -------------------------------------------------------
# Only once a cosign key exists (keys/cosign.pub) and the image is published
# under a real GitHub owner. Local test builds skip this.
if [[ -f /ctx/keys/cosign.pub && "${IMAGE_VENDOR}" != "localhost" ]]; then
	KEY="/etc/pki/containers/${IMAGE_VENDOR}.pub"
	SCOPE="ghcr.io/${IMAGE_VENDOR}"
	install -Dm0644 /ctx/keys/cosign.pub "${KEY}"

	POLICY=/etc/containers/policy.json
	# Fedora bases ship only /usr/share/containers/policy.json, whose default accepts any
	# image. ostree-ext refuses ostree-image-signed pulls under such a default, so start
	# from it and make it Universal Blue's shape: reject by default, accept anything per
	# transport (so podman/quadlet pulls keep working), and require our signature below.
	# Bazzite's /etc policy already has that shape and is left as it is.
	if [[ ! -f "${POLICY}" ]]; then
		jq '
			if (.default | map(.type) | index("reject")) then . else
				.default = [{"type": "reject"}]
				| reduce ("docker", "docker-daemon", "atomic", "containers-storage", "dir",
					"oci", "oci-archive", "docker-archive", "tarball") as $t
					(.; .transports[$t][""] //= [{"type": "insecureAcceptAnything"}])
			end' /usr/share/containers/policy.json >"${POLICY}"
	fi
	policy=$(jq --arg scope "${SCOPE}" --arg key "${KEY}" \
		'.transports.docker[$scope] = [{"type": "sigstoreSigned", "keyPath": $key, "signedIdentity": {"type": "matchRepository"}}]' \
		"${POLICY}")
	printf '%s\n' "${policy}" >"${POLICY}"

	mkdir -p /etc/containers/registries.d
	cat >"/etc/containers/registries.d/${IMAGE_VENDOR}.yaml" <<EOT
docker:
  ${SCOPE}:
    use-sigstore-attachments: true
EOT
else
	echo "Signing policy skipped (no keys/cosign.pub or local-only vendor '${IMAGE_VENDOR}')"
fi
