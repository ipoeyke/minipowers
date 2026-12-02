#!/usr/bin/env bash
# Tests for skills/subagent-driven-development/scripts/run-suite.
set -u
. "$(dirname "$0")/lib.sh"

new_repo
raw=$PWD/raw.txt
summary=$PWD/raw-summary.md

# Run run-suite with RAW at $raw; set $status, $out (stdout), $rawc and $sum (file contents).
run_suite() {
  rm -f "$raw" "$summary"
  out=$(bash "$SCRIPTS/run-suite" "$raw" "$@" 2>&1)
  status=$?
  rawc=$(cat "$raw" 2>/dev/null)
  sum=$(cat "$summary" 2>/dev/null)
}

run_suite true 'echo ok'
assert_status all_pass_exits_0 0 "$status"
assert_eq all_pass_raw "### \$ true
### exit 0
### \$ echo ok
ok
### exit 0" "$rawc"
assert_contains all_pass_report "wrote $raw: 5 lines; summary $summary; 0 of 2 commands failed" "$out"

run_suite false 'echo after'
assert_status failing_command_exits_1 1 "$status"
assert_eq failing_command_does_not_stop_later "### \$ false
### exit 1
### \$ echo after
after
### exit 0" "$rawc"
assert_contains failing_report "1 of 2 commands failed" "$out"
assert_contains summary_lists_exit_codes '- exit 1: `false`
- exit 0: `echo after`' "$sum"

echo stale >"$raw"
bash "$SCRIPTS/run-suite" "$raw" 'echo fresh' >/dev/null 2>&1
assert_not_contains raw_is_truncated stale "$(cat "$raw")"

d=$PWD
rm -f "$d/x-summary.md" "$d/x.log-summary.md"
bash "$SCRIPTS/run-suite" "$d/x.txt" true >/dev/null 2>&1
assert_eq summary_path_from_txt yes "$([ -f "$d/x-summary.md" ] && echo yes)"
bash "$SCRIPTS/run-suite" "$d/x.log" true >/dev/null 2>&1
assert_eq summary_path_without_txt yes "$([ -f "$d/x.log-summary.md" ] && echo yes)"

flags_of() { printf '%s\n' "$sum" | awk '/^## Flags/{p=1;next} /^## /{p=0} p && NF'; }

run_suite "printf 'Warning: a\nDeprecationWarning: b\n1 skipped\nerror-free\n'"
assert_eq flags_listed_once_with_classes '- warning: 2, deprecat: 1, error: 1, fail: 0, skip: 1
- line 2 [warning]: Warning: a
- line 3 [warning, deprecat]: DeprecationWarning: b
- line 4 [skip]: 1 skipped
- line 5 [error]: error-free' "$(flags_of)"
assert_contains summary_headings '# Suite summary

## Commands' "$sum"
assert_contains summary_raw_line "Raw output: $raw, 6 lines." "$sum"

run_suite "printf 'DeprecationWarning: x\nDeprecationWarning: x\nDeprecationWarning: x\n   Warning: y\n'"
assert_eq repeated_flags_merged '- warning: 4, deprecat: 3, error: 0, fail: 0, skip: 0
- line 2 (x3) [warning, deprecat]: DeprecationWarning: x
- line 5 [warning]: Warning: y' "$(flags_of)"

run_suite "printf 'ok - test_fail_case\nWarning: w\n'" "echo 'Found 1 error.'; exit 1"
assert_eq failing_command_lines_first '- warning: 1, deprecat: 0, error: 1, fail: 1, skip: 0
- line 6 [error] exit 1: Found 1 error.
- line 3 [warning]: Warning: w
- line 2 [fail]: ok - test_fail_case' "$(flags_of)"

run_suite 'i=1; while [ $i -le 60 ]; do echo "warning $i"; i=$((i+1)); done'
assert_contains distinct_flags_capped_at_50 "- line 51 [warning]: warning 50
- and 10 more distinct lines" "$sum"
assert_not_contains distinct_flags_cap_drops_rest "warning 51" "$(flags_of)"

run_suite 'i=1; while [ $i -le 60 ]; do echo "warning $i"; i=$((i+1)); done' "echo 'boom error'; exit 2"
assert_contains failure_survives_cap "- line 64 [error] exit 2: boom error" "$(flags_of)"

long=$(printf 'x%.0s' $(seq 1 200))
run_suite "echo 'warning $long'"
assert_contains long_flag_text_truncated "- line 2 [warning]: warning $(printf 'x%.0s' $(seq 1 152))..." "$sum"

run_suite 'i=1; while [ $i -le 30 ]; do echo "line $i"; i=$((i+1)); done'
tailblock=$(printf '%s\n' "$sum" | awk '/^## Tail/{p=1;next} p')
assert_eq tail_is_last_20_lines '~~~~
line 12
line 13
line 14
line 15
line 16
line 17
line 18
line 19
line 20
line 21
line 22
line 23
line 24
line 25
line 26
line 27
line 28
line 29
line 30
### exit 0
~~~~' "$tailblock"

mkdir sub
(cd sub && bash "$SCRIPTS/run-suite" "$raw" pwd >/dev/null 2>&1)
assert_contains runs_from_repo_root "$(git rev-parse --show-toplevel)
### exit 0" "$(cat "$raw")"

run_suite "printf '%s\n' \"a b\" | tr a-z A-Z"
assert_contains shell_syntax_preserved "A B
### exit 0" "$rawc"

bash "$SCRIPTS/run-suite" >/dev/null 2>&1
noargs=$?
bash "$SCRIPTS/run-suite" "$raw" >/dev/null 2>&1
rawonly=$?
assert_status usage_exits_2 "2 2" "$noargs $rawonly"
bash "$SCRIPTS/run-suite" "$PWD/missing-dir/raw.txt" true >/dev/null 2>&1
assert_status missing_raw_directory_exits_2 2 "$?"
new_tmp
(cd "$_tmp" && GIT_CEILING_DIRECTORIES=$(dirname "$_tmp") bash "$SCRIPTS/run-suite" "$_tmp/raw.txt" true >/dev/null 2>&1)
assert_status outside_git_repository_exits_2 2 "$?"

mkdir -p sub/logs
(cd sub && bash "$SCRIPTS/run-suite" logs/out.txt true >/dev/null 2>&1)
subrc=$?
relok=no
if [ -f sub/logs/out.txt ] && [ ! -e logs ]; then relok=yes; fi
assert_status relative_raw_out_from_subdirectory "0 yes" "$subrc $relok"

run_suite 'echo x >&2'
assert_contains stderr_reaches_raw_out "x" "$(printf '%s\n' "$rawc" | grep -x x)"

run_suite 'printf x'
assert_eq no_trailing_newline_marker_own_line '### $ printf x
x
### exit 0' "$rawc"

finish
