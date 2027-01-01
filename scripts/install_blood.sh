#!/bin/sh
# Installs the pinned Blood toolchain on a Linux x86-64 CI runner.
set -eu
version=0.0.30
# The install script at that version's tag, and the archive it downloads.
installer_sha256=aa370ee4ec5204e7c76273840e27af55ca55a72f8171f29de323aae0ad6a2a6e
archive_sha256=634709a5df3dcea0b6922ad6d48c426cfe92987f1457c4a13e678ab4915cf1ab

cd "$RUNNER_TEMP"
curl -fsSLO --retry 5 --retry-all-errors "https://github.com/anomalyco/blood/raw/v$version/tools/install/install.sh"
echo "$installer_sha256  install.sh" | sha256sum -c -
# The script checks the archive against the release's SHA256SUMS.txt.
sh install.sh --version "$version"
# It records the checksum of what it installed. Compare that with the one pinned here.
test "$(cat "$HOME/.blood/toolchains/v$version/.archive-sha256")" = "$archive_sha256"
echo "$HOME/.blood/bin" >> "$GITHUB_PATH"
