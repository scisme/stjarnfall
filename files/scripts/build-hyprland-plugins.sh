#!/usr/bin/env bash
# Build the Hyprland plugin confined-floats, which keeps floating windows on the screen. This runs in a
# separate Fedora container (see "stages" in recipe.yml), so none of the build tools end up in the image.
set -euo pipefail

out=/out/usr/lib64/hyprland/plugins
mkdir -p "$out"

prepare() {
    set -e
    dnf -y install dnf5-plugins
    dnf -y copr enable lionheartp/Hyprland
    dnf -y install --setopt=install_weak_deps=False hyprland-devel gcc-c++ make cmake git-core pkgconf-pkg-config
}

# A plugin only works with the exact Hyprland it was built for. set-up-hyprland.sh checks this
finish() { # name, built file, license
    install -m755 "$2" "$out/$1.so"
    install -Dm644 "$3" "/out/usr/share/licenses/$1/LICENSE"
    rpm -q --qf '%{VERSION}-%{RELEASE}' hyprland-devel > "$out/$1.built-for"
}

confined-floats() {
    set -e
    git clone --quiet https://github.com/mennemann/hyprland-confined-floats /tmp/confined-floats
    # The version for Hyprland 0.57. The project doesn't list versions, so a newer Hyprland may need a newer one
    git -C /tmp/confined-floats checkout --quiet 861f1220a5a37c13284ce5d24a3cf6c046fe2d38
    # It also shrinks floating windows that go fullscreen, to fit between the bar and the dock. Leave those alone
    source=/tmp/confined-floats/src/main.cpp
    sed -i -e 's|^#include <hyprland/src/plugins/PluginAPI.hpp>|&\n#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>|' \
        -e 's/if (!WINDOW || !WINDOW->m_ruleApplicator)/if (!WINDOW || !WINDOW->m_ruleApplicator || Fullscreen::controller()->isFullscreen(WINDOW))/' "$source"
    [ "$(grep -cE 'FullscreenController.hpp|isFullscreen\(WINDOW\)' "$source")" = 2 ]
    cmake -S /tmp/confined-floats -B /tmp/confined-floats/build -DCMAKE_BUILD_TYPE=Release
    cmake --build /tmp/confined-floats/build
    finish confined-floats /tmp/confined-floats/build/libconfined-floats.so /tmp/confined-floats/LICENSE
}

# Plugins are nice to have. The image works without them, so don't hold back other updates
( prepare ) || true
for plugin in confined-floats; do
    # Not in an "if" or before "||", because that would turn off "set -e" inside the function
    set +e
    ( "$plugin" )
    result=$?
    set -e
    if [ "$result" -ne 0 ]; then
        rm -f "$out/$plugin".*
        echo "::warning::Could not build the Hyprland plugin $plugin"
    fi
done
