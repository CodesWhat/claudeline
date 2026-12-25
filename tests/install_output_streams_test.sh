#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
. "$repo_root/tests/install_test_helpers.sh"
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
bash_bin=$(command -v bash)
grep_bin=$(command -v grep)
orig_path=$PATH
esc=$'\033'

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

assert_file_contains() {
    local needle=$1
    local file=$2
    local label=$3

    if ! "$grep_bin" -Fq "$needle" "$file"; then
        printf 'FAIL: %s\nmissing: %s\nfile: %s\n' "$label" "$needle" "$file" >&2
        exit 1
    fi
}

assert_file_lacks() {
    local needle=$1
    local file=$2
    local label=$3

    if "$grep_bin" -Fq "$needle" "$file"; then
        printf 'FAIL: %s\nunexpected: %q\nfile: %s\n' "$label" "$needle" "$file" >&2
        exit 1
    fi
}

home_dir="$tmpdir/home"
shim_dir="$tmpdir/shim"
empty_dir="$tmpdir/empty"
download_dir="$tmpdir/downloads"
installer="$tmpdir/install.sh"
mkdir -p "$home_dir" "$shim_dir" "$empty_dir" "$download_dir/lib"

cp "$repo_root/statusline.sh" "$download_dir/statusline.sh"
cp "$repo_root/lib/statusline_display.sh" "$download_dir/lib/statusline_display.sh"
cp "$repo_root/lib/statusline_themes.sh" "$download_dir/lib/statusline_themes.sh"
cp "$repo_root/lib/statusline_usage.sh" "$download_dir/lib/statusline_usage.sh"
prepare_installer_copy "$repo_root" "$installer"

cat > "$shim_dir/curl" <<'EOS'
#!/usr/bin/env bash
set -euo pipefail

src_root=${TEST_DOWNLOAD_ROOT:?}
output=""
url=""

while [ "$#" -gt 0 ]; do
    case "$1" in
        -o)
            output=$2
            shift 2
            ;;
        -*)
            shift
            ;;
        *)
            url=$1
            shift
            ;;
    esac
done

case "$url" in
    */statusline.sh) src="$src_root/statusline.sh" ;;
    */lib/statusline_display.sh) src="$src_root/lib/statusline_display.sh" ;;
    */lib/statusline_themes.sh) src="$src_root/lib/statusline_themes.sh" ;;
    */lib/statusline_usage.sh) src="$src_root/lib/statusline_usage.sh" ;;
    *)
        printf 'unexpected curl url: %s\n' "$url" >&2
        exit 99
        ;;
esac

cp "$src" "$output"
EOS
chmod +x "$shim_dir/curl"

cat > "$shim_dir/git" <<'EOS'
#!/usr/bin/env bash
exit 0
EOS
chmod +x "$shim_dir/git"

export HOME="$home_dir"
export PATH="$shim_dir:$orig_path"
export TEST_DOWNLOAD_ROOT="$download_dir"
unset CLAUDE_CONFIG_DIR NO_COLOR

# Piped success: plain text on stdout, nothing on stderr.
"$bash_bin" "$installer" > "$tmpdir/install.out" 2> "$tmpdir/install.err" \
    || fail "piped install succeeds"
assert_file_contains "claudeline installed" "$tmpdir/install.out" "success is reported on stdout"
assert_file_lacks "$esc" "$tmpdir/install.out" "piped install writes no ESC byte"
[ ! -s "$tmpdir/install.err" ] || fail "successful install writes nothing to stderr"

# Missing dependencies: the whole failure block goes to stderr.
if PATH="$empty_dir" "$bash_bin" "$installer" > "$tmpdir/deps.out" 2> "$tmpdir/deps.err"; then
    fail "installer exits nonzero when a dependency is missing"
fi
assert_file_contains "✗ Missing required dependencies:" "$tmpdir/deps.err" "missing dependency is reported on stderr"
assert_file_contains "Install with:" "$tmpdir/deps.err" "install help is reported on stderr"
assert_file_lacks "✗" "$tmpdir/deps.out" "no failure marker on stdout for a missing dependency"
assert_file_lacks "Install with:" "$tmpdir/deps.out" "no install help on stdout"
assert_file_lacks "$esc" "$tmpdir/deps.err" "piped failure writes no ESC byte"

# Checksum mismatch: same contract.
printf 'tampered-usage\n' > "$download_dir/lib/statusline_usage.sh"
if "$bash_bin" "$installer" > "$tmpdir/sum.out" 2> "$tmpdir/sum.err"; then
    fail "installer exits nonzero on a checksum mismatch"
fi
assert_file_contains "✗ Checksum mismatch for lib/statusline_usage.sh" "$tmpdir/sum.err" "mismatch is reported on stderr"
assert_file_contains "expected:" "$tmpdir/sum.err" "expected checksum is on stderr"
assert_file_contains "actual:" "$tmpdir/sum.err" "actual checksum is on stderr"
assert_file_contains "✗ Failed to download claudeline" "$tmpdir/sum.err" "download failure is reported on stderr"
assert_file_lacks "✗" "$tmpdir/sum.out" "no failure marker on stdout for a checksum mismatch"
assert_file_lacks "expected:" "$tmpdir/sum.out" "no checksum detail on stdout"

# Piped uninstall.
"$bash_bin" "$repo_root/uninstall.sh" > "$tmpdir/uninstall.out" 2> "$tmpdir/uninstall.err" \
    || fail "piped uninstall succeeds"
assert_file_contains "claudeline uninstalled" "$tmpdir/uninstall.out" "uninstall is reported on stdout"
assert_file_lacks "$esc" "$tmpdir/uninstall.out" "piped uninstall writes no ESC byte"
assert_file_lacks "$esc" "$tmpdir/uninstall.err" "piped uninstall writes no ESC byte to stderr"

# Color under a pseudo-terminal. script(1) takes different arguments on BSD
# (macOS) and util-linux.
run_in_pty() {
    local output=$1
    shift

    case "$(uname -s)" in
        Darwin)
            script -q /dev/null "$@" < /dev/null > "$output" 2>&1 || true
            ;;
        Linux)
            local command=""
            command=$(printf '%q ' "$@")
            SHELL="$bash_bin" script -qec "$command" /dev/null < /dev/null > "$output" 2>&1 || true
            ;;
    esac
}

case "$(uname -s)" in
    Darwin | Linux)
        command -v script >/dev/null 2>&1 || fail "script(1) is required for the pty checks"

        run_in_pty "$tmpdir/tty.out" "$bash_bin" "$repo_root/uninstall.sh"
        assert_file_contains "claudeline uninstalled" "$tmpdir/tty.out" "pty uninstall runs"
        assert_file_contains "$esc" "$tmpdir/tty.out" "terminal uninstall is colored"

        NO_COLOR='' run_in_pty "$tmpdir/tty-empty.out" "$bash_bin" "$repo_root/uninstall.sh"
        assert_file_contains "$esc" "$tmpdir/tty-empty.out" "empty NO_COLOR keeps color"

        NO_COLOR=1 run_in_pty "$tmpdir/tty-plain.out" "$bash_bin" "$repo_root/uninstall.sh"
        assert_file_contains "claudeline uninstalled" "$tmpdir/tty-plain.out" "pty NO_COLOR uninstall runs"
        assert_file_lacks "$esc" "$tmpdir/tty-plain.out" "NO_COLOR disables uninstall color"

        run_in_pty "$tmpdir/tty-install.out" env PATH="$empty_dir" "$bash_bin" "$installer"
        assert_file_contains "Missing required dependencies:" "$tmpdir/tty-install.out" "pty install runs"
        assert_file_contains "$esc" "$tmpdir/tty-install.out" "terminal install is colored"

        NO_COLOR=1 run_in_pty "$tmpdir/tty-install-plain.out" env PATH="$empty_dir" "$bash_bin" "$installer"
        assert_file_contains "Missing required dependencies:" "$tmpdir/tty-install-plain.out" "pty NO_COLOR install runs"
        assert_file_lacks "$esc" "$tmpdir/tty-install-plain.out" "NO_COLOR disables install color"
        ;;
esac

printf 'ok\n'
