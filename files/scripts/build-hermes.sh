#!/usr/bin/env bash
# Hermes Agent, an AI agent for the terminal. It needs an older Python than Fedora's own, and exactly the packages in its lock file.
# Left out: its web page, its second interface that needs Node, and the parts for chat services.
# To update it: change the version, and take the new checksum from "sha256sum" of the file. "hermes update" can't do it on the computer
set -euo pipefail

version=1.1.2
checksum=286541abb2def8b508cc7b0e795efe30412b5e907cb4fb608f2a2d6c79ec908e

dnf -y -q install --setopt=install_weak_deps=False python3.14 uv git-core tar gzip
made=$(mktemp -d)
curl -sSfL --retry 3 -o "$made/hermes.tar.gz" "https://github.com/NousResearch/hermes-agent/archive/refs/tags/v$version.tar.gz"
echo "$checksum  $made/hermes.tar.gz" | sha256sum -c -
tar -xzf "$made/hermes.tar.gz" -C "$made"
cd "$made/hermes-agent-$version"

home=/usr/lib/hermes
export UV_PROJECT_ENVIRONMENT=$home/venv UV_PYTHON=/usr/bin/python3.14 UV_PYTHON_DOWNLOADS=never UV_LINK_MODE=copy
# /usr can't be changed on the computer, and its files have no real dates, so Python gets its compiled files here and doesn't check dates
export UV_COMPILE_BYTECODE=1 PYC_INVALIDATION_MODE=UNCHECKED_HASH
export HERMES_NIX_BUILD=1 # built by someone else than Hermes itself
uv sync --frozen --no-dev --no-editable --quiet
find skills optional-skills plugins locales \( -name __pycache__ -o -name index-cache \) -prune -exec rm -r {} +
cp -r skills optional-skills plugins locales "$home/"
python3.14 -m compileall -q --invalidation-mode unchecked-hash "$home/plugins"
install -Dm644 LICENSE /out/usr/share/licenses/hermes-agent/LICENSE
python3.14 scripts/write_install_stamp.py --output "$home/install-stamp.json" --commit "v$version" \
    --base-version "$version" --distance 0 --update-mechanism external

mkdir -p /out/usr/lib /out/usr/bin
cat > /out/usr/bin/hermes <<END
#!/usr/bin/bash
export HERMES_INSTALL_ROOT=$home HERMES_BUNDLED_SKILLS=$home/skills HERMES_OPTIONAL_SKILLS=$home/optional-skills
export HERMES_BUNDLED_PLUGINS=$home/plugins HERMES_BUNDLED_LOCALES=$home/locales HERMES_PYTHON=$home/venv/bin/python3
export HERMES_BIN=/usr/bin/hermes HERMES_REVISION=v$version
exec $home/venv/bin/hermes "\$@"
END
chmod 755 /out/usr/bin/hermes
cp -r "$home" /out/usr/lib/
HOME=$made /out/usr/bin/hermes --version
