#!/usr/bin/env bash
# Herdr keeps terminals with coding agents running in the background. The corner of the screen shows them, see herdr-helper.
# To update it: change the version, and take the new checksum from the release page. "herdr update" can't do it on the computer
set -euo pipefail

version=0.9.5
checksum=14d9e8bc8b4a9e0118d77c32266f76d461f09b40342eb23752960bd89f59929d
source=https://github.com/herdrdev/herdr

made=$(mktemp -d)
curl -sSfL --retry 3 -o "$made/herdr" "$source/releases/download/v$version/herdr-linux-x86_64"
echo "$checksum  $made/herdr" | sha256sum -c -
curl -sSfL --retry 3 -o "$made/LICENSE" "https://raw.githubusercontent.com/herdrdev/herdr/v$version/LICENSE"
install -Dm755 "$made/herdr" /usr/bin/herdr
install -Dm644 "$made/LICENSE" /usr/share/licenses/herdr/LICENSE
rm -r "$made"
