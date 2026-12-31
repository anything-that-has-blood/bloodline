#!/bin/sh
# Tags and releases the version in packages/core/package.blood, unless it has a tag already. CI runs it.
#   scripts/release.sh notes     only shows the notes
set -eu
cd "$(dirname "$0")/.."

version=$(sed -n 's/^ *version: "\(.*\)"$/\1/p' packages/core/package.blood)
[ -n "$version" ] || { echo "packages/core/package.blood has no version" >&2; exit 1; }
for package in packages/*/package.blood examples/*/package.blood tests/*/package.blood tools/*/package.blood docs/package.blood; do
    grep -q "^ *version: \"$version\"$" "$package" || { echo "$package does not have version $version" >&2; exit 1; }
done

# The section of this version in the changelog.
notes=$(awk -v head="## $version - " '/^## /{ on = index($0, head) == 1; next } on' CHANGELOG.md)
[ -n "$notes" ] || { echo "CHANGELOG.md has no section \"## $version - <date>\"" >&2; exit 1; }
if [ "${1:-}" = notes ]; then echo "$notes"; exit; fi

# Asks for the tag alone: a failure of the network must not look like a missing tag.
tags=$(git ls-remote --tags origin "refs/tags/v$version")
if [ -n "$tags" ]; then echo "v$version is released already"; exit; fi
gh release create "v$version" --target "$(git rev-parse HEAD)" --title "Bloodline $version" --notes "$notes" --generate-notes
