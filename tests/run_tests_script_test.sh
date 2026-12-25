#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
runner="$repo_root/scripts/run-tests.sh"
tmpdir=$(mktemp -d)
runner_pid=""
cleanup() {
    [ -z "$runner_pid" ] || kill -TERM "$runner_pid" 2>/dev/null || true
    rm -rf "$tmpdir"
}
trap cleanup EXIT

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    [ ! -f "$tmpdir/output" ] || cat "$tmpdir/output" >&2
    exit 1
}

run_runner() {
    local jobs=$1
    shift
    status=0
    TEST_JOBS="$jobs" bash "$runner" "$@" >"$tmpdir/output" 2>&1 || status=$?
}

assert_status() {
    [ "$status" -eq "$1" ] || fail "$2: expected exit $1, got $status"
}

assert_line() {
    grep -Fxq "$1" "$tmpdir/output" || fail "$2: missing line '$1'"
}

fixture() {
    cat > "$tmpdir/$1"
}

fixture first.sh <<'FIXTURE'
echo "quiet on success"
FIXTURE
fixture second.sh <<'FIXTURE'
if read -r _line; then exit 9; fi
FIXTURE
fixture broken.sh <<'FIXTURE'
echo "broken: first line"
echo "broken: second line" >&2
printf 'broken: unterminated'
exit 3
FIXTURE
fixture killed.sh <<'FIXTURE'
kill -KILL $$
FIXTURE

run_runner 4 "$tmpdir/first.sh" "$tmpdir/second.sh" <<< "caller input"
assert_status 0 "all pass"
assert_line "PASS: first.sh" "all pass"
assert_line "PASS: second.sh" "all pass"
assert_line "2 passed, 0 failed" "all pass"
if grep -Fq "quiet on success" "$tmpdir/output"; then
    fail "passing test output should not be printed"
fi

run_runner 1 "$tmpdir/broken.sh" "$tmpdir/killed.sh" "$tmpdir/first.sh"
assert_status 1 "failures"
assert_line "FAIL: broken.sh (exit 3)" "failures"
assert_line "broken: first line" "failures"
assert_line "broken: second line" "failures"
assert_line "broken: unterminated" "failures"
assert_line "FAIL: killed.sh (exit 137)" "a signaled test fails"
assert_line "PASS: first.sh" "tests after a failure still run"
assert_line "1 passed, 2 failed" "failures"

status=0
(cd "$tmpdir" && TEST_JOBS=1 bash "$runner" first.sh) >"$tmpdir/output" 2>&1 || status=$?
assert_status 0 "relative path from another directory"

run_runner 4 "$tmpdir/first.sh" "$tmpdir/missing.sh"
assert_status 2 "nonexistent file"
assert_line "run-tests: no such test file: $tmpdir/missing.sh" "nonexistent file"
if grep -q '^PASS:' "$tmpdir/output"; then
    fail "no test should run when a named file is missing"
fi

for bad_jobs in 0 -1 two 1.5 ''; do
    run_runner "$bad_jobs" "$tmpdir/first.sh"
    assert_status 2 "TEST_JOBS='$bad_jobs'"
    assert_line "run-tests: TEST_JOBS must be a positive integer, got '$bad_jobs'" "TEST_JOBS='$bad_jobs'"
done

mkdir -p "$tmpdir/empty/scripts" "$tmpdir/empty/tests"
cp "$runner" "$tmpdir/empty/scripts/"
status=0
bash "$tmpdir/empty/scripts/run-tests.sh" >"$tmpdir/output" 2>&1 || status=$?
assert_status 2 "no tests found"

# Each of these passes only if the other is running at the same time.
for pair in left:right right:left; do
    fixture "${pair%:*}.sh" <<FIXTURE
: > "$tmpdir/${pair%:*}.started"
attempt=0
while [ ! -e "$tmpdir/${pair#*:}.started" ]; do
    [ "\$attempt" -lt 600 ] || exit 1
    sleep 0.05
    attempt=\$((attempt + 1))
done
FIXTURE
done
status=0
env -u TEST_JOBS bash "$runner" "$tmpdir/left.sh" "$tmpdir/right.sh" >"$tmpdir/output" 2>&1 || status=$?
assert_status 0 "tests run side by side by default"
assert_line "2 passed, 0 failed" "tests run side by side by default"

# An interrupt stops the running tests, including processes in their own
# sessions, and removes the runner's temp directory.
fixture hang.sh <<FIXTURE
sleep 60 &
child=\$!
perl -MPOSIX=setsid -e 'setsid(); exec @ARGV' sleep 60 &
printf '%s %s %s\n' "\$\$" "\$child" "\$!" > "$tmpdir/hang.tmp"
mv "$tmpdir/hang.tmp" "$tmpdir/hang.pids"
wait
FIXTURE
for case_spec in INT:130 TERM:143; do
    signal=${case_spec%:*}
    rm -f "$tmpdir/hang.pids"
    mkdir "$tmpdir/runner-$signal"
    TMPDIR="$tmpdir/runner-$signal" TEST_JOBS=2 \
        perl -e '$SIG{INT} = "DEFAULT"; exec @ARGV' bash "$runner" "$tmpdir/hang.sh" \
        >"$tmpdir/output" 2>&1 &
    runner_pid=$!
    attempt=0
    while [ ! -e "$tmpdir/hang.pids" ]; do
        [ "$attempt" -lt 600 ] || fail "$signal: hanging fixture never started"
        sleep 0.05
        attempt=$((attempt + 1))
    done
    kill -s "$signal" "$runner_pid"
    status=0
    wait "$runner_pid" || status=$?
    runner_pid=""
    assert_status "${case_spec#*:}" "$signal"
    for pid in $(<"$tmpdir/hang.pids"); do
        attempt=0
        while kill -0 "$pid" 2>/dev/null; do
            [ "$attempt" -lt 100 ] || fail "$signal: test process $pid is still running"
            sleep 0.05
            attempt=$((attempt + 1))
        done
    done
    [ -z "$(ls -A "$tmpdir/runner-$signal")" ] || fail "$signal: runner temp directory was left behind"
done

printf 'ok\n'
