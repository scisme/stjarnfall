#!/usr/bin/env bash
# Clean up what the bazzite-portal and bazzite-updater packages leave behind:
# Bazzite adds these files itself, so removing the packages doesn't touch them.
set -euo pipefail

# Portal opens at first login through this autostart entry
rm -f /etc/skel/.config/autostart/bazzite-portal.desktop

# Portal's pins in the default taskbar and start menu
portal=io.github.ublue_os.yafti_gtk.desktop
{ grep -rlF "$portal" /usr/share/plasma /usr/share/kde-settings || true; } |
    while read -r file; do
        echo "Removing Portal pin from $file"
        sed -i -e "/^[[:space:]]*\"applications:$portal\",\{0,1\}[[:space:]]*$/d" \
            -e "s/$portal;//g" "$file"
    done

# "ujust add-updater-to-steam" needs the removed app
sed -i '/93-bazzite-update\.just/d' /usr/share/ublue-os/justfile
rm -f /usr/share/ublue-os/just/93-bazzite-update.just

# Fail the build instead of shipping an image that can't update itself
rpm -q uupd
systemctl is-enabled uupd.timer
