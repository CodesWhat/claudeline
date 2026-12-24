#!/usr/bin/env bash
# Verify the SHA-256 values committed in install.sh match the shipped files.
# install.sh downloads those files from main, so a mismatch breaks live installs.
#
#   bash scripts/check-install-checksums.sh [root-dir]

set -uo pipefail

root=${1:-$(dirname "${BASH_SOURCE[0]}")/..}
installer="$root/install.sh"

if command -v shasum >/dev/null 2>&1; then
    hash_cmd=(shasum -a 256)
elif command -v sha256sum >/dev/null 2>&1; then
    hash_cmd=(sha256sum)
else
    printf 'need shasum or sha256sum on PATH\n' >&2
    exit 1
fi

if [ ! -f "$installer" ]; then
    printf 'missing installer: %s\n' "$installer" >&2
    exit 1
fi

failed=0
for pair in \
    "statusline.sh:STATUSLINE_SHA256" \
    "lib/statusline_themes.sh:THEMES_LIB_SHA256" \
    "lib/statusline_display.sh:DISPLAY_LIB_SHA256" \
    "lib/statusline_usage.sh:USAGE_LIB_SHA256"; do
    file="${pair%%:*}"
    var="${pair##*:}"
    if [ ! -f "$root/$file" ]; then
        printf 'missing shipped file: %s (drop it from scripts/check-install-checksums.sh and install.sh)\n' "$file" >&2
        failed=1
        continue
    fi
    expected=$(grep "^${var}=" "$installer" | cut -d'"' -f2)
    if [ -z "$expected" ]; then
        printf 'no %s in install.sh for %s\n' "$var" "$file" >&2
        failed=1
        continue
    fi
    actual=$("${hash_cmd[@]}" < "$root/$file" | cut -d' ' -f1)
    if [ "$actual" != "$expected" ]; then
        printf 'SHA-256 mismatch: %s (update %s in install.sh)\n' "$file" "$var" >&2
        failed=1
    fi
done

exit "$failed"
