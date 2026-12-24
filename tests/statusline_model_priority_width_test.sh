#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

assert_eq() {
    local expected=$1
    local actual=$2
    local label=$3

    if [ "$actual" != "$expected" ]; then
        printf 'FAIL: %s\nexpected: %s\nactual:   %s\n' "$label" "$expected" "$actual" >&2
        exit 1
    fi
}

home_dir="$tmpdir/home"
shim_dir="$tmpdir/shim"
mkdir -p "$home_dir/.claude-usage.d" "$shim_dir"

cat > "$shim_dir/date" <<'SH'
#!/usr/bin/env bash
if [ "${1:-}" = "+%s" ]; then
    printf '1000000\n'
else
    printf '2026-04-05T12:00:00-0400\n'
fi
SH
chmod +x "$shim_dir/date"

cat > "$shim_dir/git" <<'SH'
#!/usr/bin/env bash
exit 1
SH
chmod +x "$shim_dir/git"

# A width of "unset" removes COLUMNS. A third argument of "color" leaves colors on.
render_lines() {
    local width=$1
    local output_file=$2
    local color_mode=${3:-plain}
    local model=${4:-Claude Sonnet 4}
    local env_args=(-u CLAUDE_CODE_AUTO_COMPACT_WINDOW -u CLAUDE_AUTOCOMPACT_PCT_OVERRIDE -u COLUMNS -u NO_COLOR)

    [ "$color_mode" = color ] || env_args+=(NO_COLOR=1)
    [ "$width" = unset ] || env_args+=("COLUMNS=$width")

    cat <<JSON | env "${env_args[@]}" \
        CLAUDELINE_SEGMENTS="context,git,pace,burst,duration,tokens,effort,model,stale" \
        PATH="$shim_dir:$PATH" HOME="$home_dir" NOW=1000000 \
        bash "$repo_root/statusline.sh" > "$output_file"
{
  "model": {"display_name": "$model"},
  "workspace": {"current_dir": "/tmp/demo"},
  "cost": {
    "total_duration_ms": 300000
  },
  "context_window": {
    "current_usage": {
      "input_tokens": 100,
      "output_tokens": 0,
      "cache_creation_input_tokens": 0,
      "cache_read_input_tokens": 900
    },
    "context_window_size": 200000
  },
  "effort": {"level": "max"},
  "thinking": {"enabled": true},
  "rate_limits": {
    "seven_day": {"used_percentage": "_", "resets_at": "_"},
    "five_hour": {"used_percentage": "_", "resets_at": "_"}
  }
}
JSON
}

render_lines 120 "$tmpdir/full-width.txt"
full_first_line=$(sed -n '1p' "$tmpdir/full-width.txt")
full_second_line=$(sed -n '2p' "$tmpdir/full-width.txt")
assert_eq '✨ ░░░░░░░░░░  ·  demo  ·  Claude Sonnet 4  ·  🔥max' "$full_first_line" "full-width statusline renders all line-one segments"
assert_eq '      1K/200K  ·  ⏱️ 5m' "$full_second_line" "full-width statusline renders all line-two segments"

assert_render() {
    local width=$1 first=$2 second=$3 label=$4

    render_lines "$width" "$tmpdir/render.txt"
    assert_eq "$first" "$(sed -n '1p' "$tmpdir/render.txt")" "$label (line one)"
    assert_eq "$second" "$(sed -n '2p' "$tmpdir/render.txt")" "$label (line two)"
}

with_model='✨ ░░░░░░░░░░  ·  demo  ·  Claude Sonnet 4'
without_model='✨ ░░░░░░░░░░  ·  demo'
both_line_two='      1K/200K  ·  ⏱️ 5m'

# Lines stay four cells inside COLUMNS. The model line is exactly 42 cells.
assert_render 46 "$with_model" "$both_line_two" "46 columns keeps context, git, and model"
assert_render 45 "$without_model" "$both_line_two" "45 columns drops the model"
assert_render 50 "$with_model" "$both_line_two" "50 columns drops effort, the full line exceeds 46"
# The full line is exactly 52 cells.
assert_render 56 "$full_first_line" "$both_line_two" "56 columns keeps effort"
assert_render 55 "$with_model" "$both_line_two" "55 columns drops effort"

esc=$'\033'
for width in 46 45 10; do
    render_lines "$width" "$tmpdir/plain.txt"
    render_lines "$width" "$tmpdir/color.txt" color
    if ! grep -q "$esc" "$tmpdir/color.txt"; then
        printf 'FAIL: color render at %s columns has no escapes\n' "$width" >&2
        exit 1
    fi
    assert_eq "$(cat "$tmpdir/plain.txt")" "$(sed "s/$esc\[[0-9;]*m//g" "$tmpdir/color.txt")" \
        "colors do not change the chosen segments at $width columns"
done

# Unknown widths fall back to 120 with nothing subtracted: a 120-cell line still fits.
long_model=$(printf '%093d' 0)
for width in unset '' 0 abc; do
    render_lines "$width" "$tmpdir/fallback.txt" plain "$long_model"
    assert_eq "$without_model  ·  $long_model" "$(sed -n '1p' "$tmpdir/fallback.txt")" \
        "COLUMNS='$width' uses the 120 fallback"
done

assert_render 10 '✨ 0%' '1K/200K' "10 columns uses the compact context and unpadded tokens"

for width in 1 2 3 4; do
    assert_render "$width" '✨ 0%' '1K/200K' "$width columns still shows the top segments"
done

printf 'ok\n'
