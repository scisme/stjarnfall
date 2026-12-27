#!/usr/bin/env bash
# Build hyprbars, the plugin that adds title bars to windows. This runs in a separate Fedora
# container (see "stages" in recipe.yml), so none of the build tools end up in the image.
set -euo pipefail

out=/out/usr/lib64/hyprland/plugins
mkdir -p "$out"

build() {
    set -e
    dnf -y install dnf5-plugins
    dnf -y copr enable lionheartp/Hyprland
    dnf -y install --setopt=install_weak_deps=False hyprland-devel gcc-c++ make git-core pkgconf-pkg-config
    git clone --quiet https://github.com/hyprwm/hyprland-plugins /tmp/plugins
    # The project lists which of its versions fits each Hyprland version
    hyprland=$(grep -rhoE 'GIT_COMMIT_HASH +"[0-9a-f]{40}"' /usr/include/hyprland/src/version.h | grep -oE '[0-9a-f]{40}')
    fits=$(grep -F "\"$hyprland\"" /tmp/plugins/hyprpm.toml | head -1 | grep -oE '[0-9a-f]{40}' | sed -n 2p)
    [ -n "$fits" ] || { echo "hyprbars has no version for this Hyprland yet"; return 1; }
    git -C /tmp/plugins checkout --quiet "$fits"
    make -C /tmp/plugins/hyprbars all
    install -m755 /tmp/plugins/hyprbars/hyprbars.so "$out/"
    install -Dm644 /tmp/plugins/LICENSE /out/usr/share/licenses/hyprbars/LICENSE
    # A plugin only works with the exact Hyprland it was built for. set-up-hyprland.sh checks this
    rpm -q --qf '%{VERSION}-%{RELEASE}' hyprland-devel > "$out/hyprbars.built-for"
}

# Title bars are nice to have. The image works without them, so don't hold back other updates
( build ) || rm -f "$out"/*
[ -e "$out/hyprbars.so" ] || echo "::warning::Could not build the title bars (hyprbars)"
