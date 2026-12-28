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

chmod 755 /usr/libexec/stjarnfall-power-menu /usr/libexec/stjarnfall-shell /usr/libexec/stjarnfall-greeter \
    /usr/share/stjarnfall/shell/wifi-helper

# Notifications: our look on top of the default one, and some space around the panel
cat /usr/share/stjarnfall/notifications.css >> /etc/xdg/swaync/style.css
sed -i -E 's/("control-center-margin-(top|bottom)": )0/\18/; s/("control-center-margin-right": )0/\110/' \
    /etc/xdg/swaync/config.json
python3 -m json.tool /etc/xdg/swaync/config.json > /dev/null

# Plugins only work with the exact Hyprland they were built for
plugins=/usr/lib64/hyprland/plugins
for plugin in hyprbars confined-floats; do
    if [ "$(cat "$plugins/$plugin.built-for" 2>/dev/null)" != "$(rpm -q --qf '%{VERSION}-%{RELEASE}' hyprland)" ]; then
        echo "::warning::The plugin $plugin doesn't fit this Hyprland, so this image doesn't have it"
        rm -f "$plugins/$plugin.so"
    fi
done

systemctl enable --force greetd.service # --force replaces the link to KDE's login screen
systemctl set-default graphical.target
systemctl --global enable stjarnfall-shell.service hyprpaper.service hypridle.service \
    hyprpolkitagent.service swaync.service

# Steam's first-start message uses a KDE tool on this base image
sed -i 's/kdialog --title=Steam --icon=steam --msgbox=/zenity --info --icon=steam --text=/' \
    /usr/bin/bazzite-steam-firstrun

# Fail the build instead of shipping an image without a working login or desktop
[ "$(basename "$(readlink /etc/systemd/system/display-manager.service)")" = greetd.service ]
test -e /usr/share/backgrounds/default.jxl
rpm -q hyprland quickshell xorg-x11-server-Xwayland terra-gamescope
# Hyprland refuses to run as root, so check the settings as "nobody" (65534). runuser
# doesn't work here, because it needs a login session and a build can't open one.
# Hyprland itself sometimes crashes during this check, so try up to three times. A mistake in the
# settings fails every time.
check_settings() {
    setpriv --reuid=65534 --regid=65534 --clear-groups env HOME=/tmp/hyprcheck XDG_RUNTIME_DIR=/tmp \
        Hyprland --verify-config --config "$1"
}
for config in /etc/xdg/hypr/hyprland.lua /usr/share/stjarnfall/greeter/hyprland.lua; do
    check_settings "$config" || check_settings "$config" || check_settings "$config"
done
