#!/usr/bin/env bash
# Remove KDE Plasma, its apps and its login screen from the Bazzite base image.
set -euo pipefail

# kde-filesystem and kf5-filesystem only hold empty folders, but virt-manager needs
# them (through xorriso), so they stay.
# (virt-manager itself is installed later, by virtualization.yml.)
pattern='^(plasma-.*|libplasma|kde-.*|kdeconnectd|kdeplasma-.*|kdegraphics-.*|kdenetwork-.*|kdebugsettings'
pattern+='|kdecoration|kdesu|kdialog|kdnssd|kf6-.*|kwin.*|kwayland|kscreen|kscreenlocker|ksystemstats|kglobalacceld'
pattern+='|kactivitymanagerd|kpipewire|kmenuedit|kinfocenter|khelpcenter|knighttime|kunifiedpush|layer-shell-qt'
pattern+='|dolphin.*|konsole.*|ark|ark-libs|breeze-.*|oxygen-.*|spectacle|filelight|kate.*|kwrite|kwrited|kfind'
pattern+='|krdc.*|krdp.*|krfb.*|krunner-.*|kamera|kjournald.*|keditbookmarks.*|ksshaskpass|kpmcore|bluedevil'
pattern+='|kaccounts-.*|kio-.*|flatpak-kcm|polkit-kde|polkit-qt6-1|signon-kwallet-extension|steamdeck-kde-.*'
pattern+='|rom-properties-kf6|xdg-desktop-portal-kde)$'

# Akonadi's uninstall scripts fail here because the image has no /var/lib/alternatives
# records, and that fails the whole removal. Remove it first without its scripts.
mapfile -t akonadi < <(rpm -qa --qf '%{NAME}\n' 'akonadi-server*')
if [ "${#akonadi[@]}" -gt 0 ]; then
    rpm -e --nodeps --noscripts "${akonadi[@]}"
    rm -rf /etc/alternatives/akonadiserverrc /etc/xdg/akonadi
fi

mapfile -t packages < <(rpm -qa --qf '%{NAME}\n' | grep -E "$pattern" | grep -vxE 'kde-filesystem|kf5-filesystem' | sort -u)
[ "${#packages[@]}" -gt 0 ] || { echo "Found no KDE packages to remove" >&2; exit 1; }
dnf5 -y remove --no-autoremove "${packages[@]}"

# Bazzite's own KDE files, which no package owns
rm -rf /usr/lib/plasmalogin /etc/skel/.config/gtk-4.0 /usr/share/xdg-terminal-exec/kde-xdg-terminals.list

# Fail the build if Plasma is still there, or if something you use went with it
for package in plasma-workspace kwin plasma-login-manager; do
    ! rpm -q "$package" || { echo "$package is still installed" >&2; exit 1; }
done
rpm -q kernel steam lutris terra-gamescope uupd bazaar NetworkManager-wifi
