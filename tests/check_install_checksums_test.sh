#!/usr/bin/env bash
set -uo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
checker="$repo_root/scripts/check-install-checksums.sh"
tmpdir=$(mktemp -d)
trap 'find "$tmpdir" -depth -delete' EXIT
bash_bin=${BASH:-bash}

failures=0

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    failures=$((failures + 1))
}

make_copy() {
    local root=$1

    mkdir -p "$root/lib"
    cp "$repo_root/install.sh" "$repo_root/statusline.sh" "$root/"
    cp "$repo_root"/lib/*.sh "$root/lib/"
}

expect_failure() {
    local root=$1
    local needle=$2
    local label=$3
    local output

    if output=$("$bash_bin" "$checker" "$root" 2>&1); then
        fail "$label (checker passed)"
    elif [[ "$output" != *"$needle"* ]]; then
        fail "$label (missing '$needle' in: $output)"
    fi
}

(cd "$tmpdir" && "$bash_bin" "$checker") || fail "real repo passes from another cwd"

make_copy "$tmpdir/clean"
"$bash_bin" "$checker" "$tmpdir/clean" || fail "unmodified copy passes"

make_copy "$tmpdir/altered"
printf '# altered\n' >> "$tmpdir/altered/statusline.sh"
printf '# altered\n' >> "$tmpdir/altered/lib/statusline_usage.sh"
expect_failure "$tmpdir/altered" "SHA-256 mismatch: statusline.sh" "altered file fails"
expect_failure "$tmpdir/altered" "SHA-256 mismatch: lib/statusline_usage.sh" "every mismatch is reported"

make_copy "$tmpdir/missing-file"
rm "$tmpdir/missing-file/lib/statusline_themes.sh"
expect_failure "$tmpdir/missing-file" "missing shipped file: lib/statusline_themes.sh" "missing file fails"

make_copy "$tmpdir/missing-var"
grep -v '^DISPLAY_LIB_SHA256=' "$repo_root/install.sh" > "$tmpdir/missing-var/install.sh"
expect_failure "$tmpdir/missing-var" "no DISPLAY_LIB_SHA256 in install.sh" "missing variable fails"

[ "$failures" -eq 0 ] || exit 1
printf 'ok\n'
