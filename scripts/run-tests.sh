#!/usr/bin/env bash
# Run tests/*_test.sh, or the test files given as arguments, TEST_JOBS at a time.
set -euo pipefail

die() {
    printf 'run-tests: %s\n' "$1" >&2
    exit 2
}

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

jobs_max=${TEST_JOBS-4}
[[ "$jobs_max" =~ ^[1-9][0-9]{0,5}$ ]] || die "TEST_JOBS must be a positive integer, got '$jobs_max'"

tests=()
if [ "$#" -gt 0 ]; then
    # Named files are relative to the caller's directory, so resolve them first.
    for file in "$@"; do
        [ -f "$file" ] || die "no such test file: $file"
        case "$file" in
            /*) tests[${#tests[@]}]=$file ;;
            *)  tests[${#tests[@]}]=$PWD/$file ;;
        esac
    done
else
    for file in "$repo_root"/tests/*_test.sh; do
        [ -f "$file" ] || die "no tests found in $repo_root/tests"
        tests[${#tests[@]}]=$file
    done
fi
cd "$repo_root"

tmpdir=""
running=""
pids=()

# Every process descended from this one, as far as ps can still trace it.
descendants() {
    ps -A -o pid= -o ppid= 2>/dev/null | awk -v root="$$" '
        { parent[$1] = $2 }
        END {
            for (pid in parent) {
                at = pid
                for (depth = 0; depth < 64 && at in parent; depth++) {
                    at = parent[at]
                    if (at == root) { print pid; break }
                }
            }
        }'
}

# Each test leads its own process group, which also catches orphans that ps can
# no longer trace back here.
stop_tests() {
    local targets index target attempt=0 alive
    targets=$(descendants) || targets=""
    for index in $running; do
        targets="$targets -${pids[$index]} ${pids[$index]}"
    done
    for target in $targets; do
        kill -TERM -- "$target" 2>/dev/null || true
    done
    while [ "$attempt" -lt 40 ]; do
        alive=0
        for target in $targets; do
            if kill -0 -- "$target" 2>/dev/null; then alive=1; fi
        done
        [ "$alive" -eq 1 ] || break
        sleep 0.05
        attempt=$((attempt + 1))
    done
    for target in $targets; do
        kill -KILL -- "$target" 2>/dev/null || true
    done
    running=""
}

cleanup() {
    [ -z "$running" ] || stop_tests
    [ -z "$tmpdir" ] || rm -rf "$tmpdir"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

tmpdir=$(mktemp -d "${TMPDIR:-/tmp}/claudeline-run-tests.XXXXXX")

total=${#tests[@]}
started=0
passed=0
failed=0
active=0

while [ "$started" -lt "$total" ] || [ "$active" -gt 0 ]; do
    while [ "$started" -lt "$total" ] && [ "$active" -lt "$jobs_max" ]; do
        # A new session per test. INT and QUIT are reset because the shell
        # ignores them in background jobs, and some tests trap them.
        perl -MPOSIX=setsid -e '
            $SIG{INT} = $SIG{QUIT} = "DEFAULT";
            setsid() >= 0 or die "setsid: $!";
            exec @ARGV or die "exec: $!";
        ' bash "${tests[$started]}" </dev/null >"$tmpdir/$started.out" 2>&1 &
        pids[$started]=$!
        running="$running $started"
        started=$((started + 1))
        active=$((active + 1))
    done

    still_running=""
    reaped=0
    for index in $running; do
        if kill -0 "${pids[$index]}" 2>/dev/null; then
            still_running="$still_running $index"
            continue
        fi
        status=0
        wait "${pids[$index]}" || status=$?
        name=${tests[$index]##*/}
        if [ "$status" -eq 0 ]; then
            passed=$((passed + 1))
            printf 'PASS: %s\n' "$name"
        else
            failed=$((failed + 1))
            printf 'FAIL: %s (exit %s)\n' "$name" "$status"
            # awk ends the last line, so the next report starts on its own.
            awk '{ print }' "$tmpdir/$index.out"
        fi
        active=$((active - 1))
        reaped=1
    done
    running=$still_running

    [ "$reaped" -eq 1 ] || sleep 0.05
done

printf '%s passed, %s failed\n' "$passed" "$failed"
if [ $((passed + failed)) -ne "$started" ] || [ "$started" -ne "$total" ]; then
    printf 'run-tests: %s tests, %s started, %s finished\n' "$total" "$started" $((passed + failed)) >&2
    exit 1
fi
[ "$failed" -eq 0 ] || exit 1
