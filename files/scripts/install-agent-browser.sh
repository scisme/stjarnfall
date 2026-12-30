#!/usr/bin/env bash
# agent-browser steers the assistant's hidden browser. It only ever runs inside the container that assistant-door makes.
# To update it: change the version, and take the new checksum from the release page
set -euo pipefail

version=0.45.1
checksum=02a8212b11c45807eea77cee4dd3cd394f5b7574106d3b7f9d289fc23b934603
source=https://github.com/vercel-labs/agent-browser

# The assistant runs in containers, and Podman keeps the browser's away from the home network
podman network create --help | grep -q unreachable || { echo "This Podman can't block networks, which the hidden browser needs"; exit 1; }
made=$(mktemp -d)
curl -sSfL --retry 3 -o "$made/agent-browser" "$source/releases/download/v$version/agent-browser-linux-x64"
echo "$checksum  $made/agent-browser" | sha256sum -c -
curl -sSfL --retry 3 -o "$made/LICENSE" "https://raw.githubusercontent.com/vercel-labs/agent-browser/v$version/LICENSE"
install -Dm755 "$made/agent-browser" /usr/libexec/stjarnfall-agent-browser
install -Dm644 "$made/LICENSE" /usr/share/licenses/agent-browser/LICENSE
rm -r "$made"
