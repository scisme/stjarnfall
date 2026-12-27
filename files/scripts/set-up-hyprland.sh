#!/usr/bin/env bash
# Turn on the login screen and the background services Hyprland needs.
set -euo pipefail

# Installing greetd adds its user to /etc/passwd, but updates don't change that file on
# a computer that already has its own. Bazzite keeps system users in /usr/lib instead.
for file in passwd group; do
    entry=$(grep '^greetd:' "/etc/$file" || true)
    if [ -n "$entry" ]; then
        grep -q '^greetd:' "/usr/lib/$file" || echo "$entry" >> "/usr/lib/$file"
        sed -i '/^greetd:/d' "/etc/$file"
    fi
    grep -q '^greetd:' "/usr/lib/$file"
done
sed -i '/^greetd:/d' /etc/shadow /etc/gshadow

chmod 755 /usr/libexec/stjarnfall-power-menu

systemctl enable --force greetd.service # --force replaces the link to KDE's login screen
systemctl set-default graphical.target
systemctl --global enable waybar.service hyprpaper.service hypridle.service \
    hyprpolkitagent.service swaync.service

# Steam's first-start message uses a KDE tool on this base image
sed -i 's/kdialog --title=Steam --icon=steam --msgbox=/zenity --info --icon=steam --text=/' \
    /usr/bin/bazzite-steam-firstrun

# Fail the build instead of shipping an image without a working login or desktop
[ "$(basename "$(readlink /etc/systemd/system/display-manager.service)")" = greetd.service ]
test -e /usr/share/backgrounds/default.jxl
rpm -q hyprland xorg-x11-server-Xwayland terra-gamescope
# Hyprland refuses to run as root, so check the settings as "nobody" (65534). runuser
# doesn't work here, because it needs a login session and a build can't open one.
setpriv --reuid=65534 --regid=65534 --clear-groups env HOME=/tmp/hyprcheck XDG_RUNTIME_DIR=/tmp Hyprland --verify-config \
    --config /etc/xdg/hypr/hyprland.lua
