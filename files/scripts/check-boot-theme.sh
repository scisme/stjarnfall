#!/usr/bin/env bash
# Fail the build if the initramfs lacks anything the boot screen needs. Without
# these files there may be no visible prompt for the disk encryption password.
set -euo pipefail

for initramfs in /usr/lib/modules/*/initramfs.img; do
    echo "Checking $initramfs"
    contents="$(lsinitrd "$initramfs")"
    for file in \
        plymouth/script.so \
        plymouth/label-freetype.so \
        fonts/Plymouth.ttf \
        themes/stjarnfall/stjarnfall.plymouth \
        themes/stjarnfall/stjarnfall.script \
        themes/stjarnfall/logo.png \
        themes/stjarnfall/entry.png \
        themes/stjarnfall/bullet.png \
        systemd-ask-password-plymouth.service; do
        grep -qF "$file" <<<"$contents" || { echo "Missing from the initramfs: $file" >&2; exit 1; }
    done
    theme="$(lsinitrd -f etc/plymouth/plymouthd.conf "$initramfs")"
    grep -q '^Theme=stjarnfall' <<<"$theme" || { echo "The initramfs uses another boot theme" >&2; exit 1; }
done
