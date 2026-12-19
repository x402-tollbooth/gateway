# Docker Image

Release images are published to GHCR for every `vX.Y.Z` tag by the
[`docker.yml`](../../.github/workflows/docker.yml) workflow.

```bash
docker run -v ./tollbooth.config.yaml:/app/tollbooth.config.yaml \
  ghcr.io/x402-tollbooth/gateway:1.3.0
```

## Tags and platforms

| Tag | Moves | Notes |
| --- | --- | --- |
| `X.Y.Z` | never | Pins one release. |
| `X.Y` | on each patch release | |
| `latest` | on each stable release | Never points to a prerelease such as `1.4.0-rc.1`. |

Every tag is a multi-arch index covering `linux/amd64` and `linux/arm64`.
For production, pin the image by digest rather than by tag.

## What is published with each release

- A **keyless [Cosign](https://docs.sigstore.dev/cosign/overview/) signature** over the image index digest.
  The certificate names this workflow and the release tag; there is no long-lived signing key.
- An **SPDX SBOM per platform** and **BuildKit SLSA provenance**, stored inside the image index.
  The Cosign signature covers the index digest, so it also covers both.
- A **GitHub build-provenance attestation** for the same digest.
- The SPDX files as a `release-image-sboms` artifact on the workflow run.

Releases published before this was introduced (up to and including `v1.3.0`) are neither signed nor attested.

## Verify an image

Requires [Cosign](https://github.com/sigstore/cosign/releases) v3 or newer, Docker with buildx, and (for the attestation) the [GitHub CLI](https://cli.github.com/).
Stop if any check fails.

```bash
export VERSION=1.3.1   # a release published after signing was introduced
export IMAGE=ghcr.io/x402-tollbooth/gateway

# Resolve the tag once and verify that immutable digest.
DIGEST=$(docker buildx imagetools inspect "$IMAGE:$VERSION" --format '{{.Manifest.Digest}}')

# 1. Signature: must come from the release workflow run for this exact tag.
cosign verify "$IMAGE@$DIGEST" \
  --certificate-identity "https://github.com/x402-tollbooth/gateway/.github/workflows/docker.yml@refs/tags/v$VERSION" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com

# 2. GitHub build provenance.
gh attestation verify "oci://$IMAGE@$DIGEST" --repo x402-tollbooth/gateway \
  --signer-workflow x402-tollbooth/gateway/.github/workflows/docker.yml \
  --source-ref "refs/tags/v$VERSION"
```

Do not widen the certificate identity (for example with a regular expression) to make a failing check pass.

## Read the SBOM

After verifying the digest as above, extract the SBOM for the platform you run:

```bash
docker buildx imagetools inspect "$IMAGE@$DIGEST" --format '{{ json .SBOM }}' \
  | jq '."linux/arm64".SPDX' > sbom-linux-arm64.spdx.json
```

Build provenance identifies the source and workflow that produced an image.
It does not establish reproducibility or the absence of vulnerabilities.
