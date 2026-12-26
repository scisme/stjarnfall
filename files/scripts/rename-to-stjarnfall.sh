#!/usr/bin/env bash
# Show the name Stjärnfall instead of Bazzite. ID, VARIANT_ID and image-info.json
# keep their Bazzite values, because Bazzite's own tools rely on them.
set -euo pipefail

os_release="${1:-/usr/lib/os-release}"
system_release="${2:-/etc/system-release}"
tips="${3:-/usr/share/ublue-os/motd/tips}"
repo=https://github.com/scisme/stjarnfall

set_field() {
    grep -q "^$1=" "$os_release" || { echo "$1 is missing from $os_release" >&2; exit 1; }
    sed -i "s|^$1=.*|$1=\"$2\"|" "$os_release"
}
set_field NAME "Stjärnfall"
set_field PRETTY_NAME "Stjärnfall"
set_field LOGO stjarnfall-logo
set_field DEFAULT_HOSTNAME stjarnfall
set_field HOME_URL "$repo"
set_field SUPPORT_URL "$repo/issues"
set_field BUG_REPORT_URL "$repo/issues"

# The boot menu may not be able to draw "ä"
sed -i '/^BOOTLOADER_NAME=/s/Bazzite/Stjarnfall/' "$os_release"
sed -i 's/^Bazzite /Stjarnfall /' "$system_release"

# Tips in the terminal welcome message. The rollback helper only offers
# Bazzite's own images, so drop that tip. Links are lowercase and stay as they are.
find "$tips" -name '*.md' -exec sed -i -e '/bazzite-rollback-helper/d' -e 's/Bazzite/Stjärnfall/g' {} +
