#!/usr/bin/env bash
# Use the Stjärnfall star for the app launcher. Bazzite's desktop themes give the
# launcher the icon "distributor-logo-steamdeck", a link to the Bazzite logo.
# Repointing that link also covers users whose panel already exists.
set -euo pipefail

icons="${1:-/usr/share/icons/hicolor}"
test -f "$icons/scalable/places/stjarnfall-logo.svg"
ln -sfn stjarnfall-logo.svg "$icons/scalable/places/distributor-logo-steamdeck.svg"
gtk-update-icon-cache -f -t "$icons"
