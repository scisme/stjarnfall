#!/usr/bin/env bash
# OpenCode, a coding agent for the terminal.
# To update it: change the version, and take the new checksum from the release page. "opencode upgrade" can't do it on the computer
set -euo pipefail

version=2.7.0
checksum=da3079ad0a80fa2c4c751ac5a14e1d6f7877f2529cbc417a039fe563e7171c60
source=https://github.com/anomalyco/opencode

made=$(mktemp -d)
curl -sSfL --retry 3 -o "$made/opencode.tar.gz" "$source/releases/download/v$version/opencode-linux-x64.tar.gz"
echo "$checksum  $made/opencode.tar.gz" | sha256sum -c -
curl -sSfL --retry 3 -o "$made/LICENSE" "https://raw.githubusercontent.com/anomalyco/opencode/v$version/LICENSE"
tar -xzf "$made/opencode.tar.gz" -C "$made" opencode
install -Dm755 "$made/opencode" /usr/bin/opencode
install -Dm644 "$made/LICENSE" /usr/share/licenses/opencode/LICENSE
HOME=$made opencode --version
rm -r "$made"
