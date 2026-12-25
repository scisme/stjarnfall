# Stjärnfall &nbsp; [![bluebuild build badge](https://github.com/scisme/stjarnfall/actions/workflows/build.yml/badge.svg)](https://github.com/scisme/stjarnfall/actions/workflows/build.yml)

**stjärnfall** */ˈɧæːɳˌfal/* (Swedish) · *SHAIRN-fahl*

*noun, neuter* (ett stjärnfall, pl. stjärnfall)

1. A shooting star; a meteor seen streaking across the night sky.

*Etymology:* from *stjärna* ("star") + *fall* ("fall").

## Installation

> [!WARNING]  
> [This is an experimental feature](https://www.fedoraproject.org/wiki/Changes/OstreeNativeContainerStable), try at your own discretion.

To rebase an existing atomic Fedora installation to the latest build:

- First rebase to the unsigned image, to get the proper signing keys and policies installed:
  ```
  rpm-ostree rebase ostree-unverified-registry:ghcr.io/scisme/stjarnfall:latest
  ```
- Reboot to complete the rebase:
  ```
  systemctl reboot
  ```
- Then rebase to the signed image, like so:
  ```
  rpm-ostree rebase ostree-image-signed:docker://ghcr.io/scisme/stjarnfall:latest
  ```
- Reboot again to complete the installation
  ```
  systemctl reboot
  ```

The `latest` tag will automatically point to the latest build. The image is based on [Bazzite](https://bazzite.gg) and tracks its `stable` tag (`image-version` in `recipe.yml`), so major Fedora version upgrades will come automatically when Bazzite makes them. Pin `image-version` to a specific Bazzite tag if you want to avoid that.

## ISO

If built on Fedora Atomic, you can generate an offline ISO with the instructions available [here](https://blue-build.org/how-to/generate-iso/#_top). These ISOs cannot unfortunately be distributed on GitHub for free due to large sizes, so for public projects something else has to be used for hosting.

## Verification

These images are signed with [Sigstore](https://www.sigstore.dev/)'s [cosign](https://github.com/sigstore/cosign). You can verify the signature by downloading the `cosign.pub` file from this repo and running the following command:

```bash
cosign verify --key cosign.pub ghcr.io/scisme/stjarnfall
```
