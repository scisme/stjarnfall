#!/usr/bin/env bash
# Use the Stjärnfall boot screen (/usr/share/plymouth/themes/stjarnfall).
set -euo pipefail

plymouth-set-default-theme stjarnfall
test "$(plymouth-set-default-theme)" = stjarnfall
