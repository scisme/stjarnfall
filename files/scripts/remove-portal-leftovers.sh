#!/usr/bin/env bash
# Clean up what the bazzite-portal and bazzite-updater packages leave behind:
# Bazzite adds these files itself, so removing the packages doesn't touch them.
set -euo pipefail

# Portal opens at first login through this autostart entry
rm -f /etc/skel/.config/autostart/bazzite-portal.desktop

# "ujust add-updater-to-steam" needs the removed app
sed -i '/93-bazzite-update\.just/d' /usr/share/ublue-os/justfile
rm -f /usr/share/ublue-os/just/93-bazzite-update.just

# Fail the build instead of shipping an image that can't update itself
rpm -q uupd
systemctl is-enabled uupd.timer
