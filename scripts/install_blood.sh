#!/bin/sh
# Installs the pinned Blood toolchain on a Linux x86-64 CI runner.
set -eu
version=0.0.25
# The install script at that version's tag, and the archive it downloads.
installer_sha256=274a4dcb8b763c0f565110f77aa764f26b1d46dd071cbed569ecf195ede8adb3
archive_sha256=0c5e90877eda2a174500dbe02f37b35b0c5e771a7e60919b3eb42cb517fd7e84

cd "$RUNNER_TEMP"
curl -fsSLO --retry 5 --retry-all-errors "https://github.com/anomalyco/blood/raw/v$version/tools/install/install.sh"
echo "$installer_sha256  install.sh" | sha256sum -c -
# The script checks the archive against the release's SHA256SUMS.txt.
sh install.sh --version "$version"
# It records the checksum of what it installed. Compare that with the one pinned here.
test "$(cat "$HOME/.blood/toolchains/v$version/.archive-sha256")" = "$archive_sha256"
echo "$HOME/.blood/bin" >> "$GITHUB_PATH"
