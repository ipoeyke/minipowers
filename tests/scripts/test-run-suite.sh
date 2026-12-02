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
# Print one class's block (its header line and entries) from the Flags section.
class_of() { flags_of | awk -v c="- $1:" 'index($0, c) == 1 {p=1; print; next} /^- /{p=0} p'; }

run_suite "printf 'Warning: a\nDeprecationWarning: b\n1 skipped\nerror-free\n'"
assert_eq flags_per_class_with_text '- error: 1 line, 1 distinct
  - line 5: error-free
- fail: 0
- warning: 2 lines, 2 distinct
  - line 2: Warning: a
  - line 3: DeprecationWarning: b
- deprecat: 1 line, 1 distinct
  - line 3: DeprecationWarning: b
- skip: 1 line, 1 distinct
  - line 4: 1 skipped' "$(flags_of)"
assert_contains summary_headings '# Suite summary

## Commands' "$sum"
assert_contains summary_raw_line "Raw output: $raw, 6 lines." "$sum"

run_suite "printf 'DeprecationWarning: x\nDeprecationWarning: x\nDeprecationWarning: x\n   Warning: y\n'"
assert_eq repeated_flags_merged_with_line_numbers '- warning: 4 lines, 2 distinct
  - lines 2, 3, 4 (x3): DeprecationWarning: x
  - line 5: Warning: y' "$(class_of warning)"

run_suite 'i=1; while [ $i -le 8 ]; do echo "DeprecationWarning: x"; i=$((i+1)); done'
assert_contains repeat_line_numbers_capped_at_5 "  - lines 2, 3, 4, 5, 6 and 3 more (x8): DeprecationWarning: x" "$sum"

run_suite 'i=1; while [ $i -le 60 ]; do echo "warning $i"; i=$((i+1)); done'
assert_contains distinct_flags_capped_at_20 "- warning: 60 lines, 60 distinct" "$sum"
assert_contains distinct_flags_capped_last_shown "  - line 21: warning 20
  - and 40 more distinct" "$sum"

run_suite 'i=1; while [ $i -le 60 ]; do echo "DeprecationWarning: call $i"; i=$((i+1)); done; echo "ERROR: connection refused"'
assert_contains errors_keep_own_slots "- error: 1 line, 1 distinct
  - line 62: ERROR: connection refused" "$(flags_of)"

long=$(printf 'x%.0s' $(seq 1 200))
run_suite "echo 'warning $long'"
assert_contains long_flag_text_truncated "  - line 2: warning $(printf 'x%.0s' $(seq 1 152))..." "$sum"

run_suite "echo 'FAILED $long-a'; echo 'FAILED $long-b'"
assert_contains long_lines_not_merged_by_prefix "- fail: 2 lines, 2 distinct" "$sum"

run_suite "echo 'warnings $(printf 'é%.0s' $(seq 1 100))'"
# macOS iconv fails writing to /dev/null, so convert into a file.
iconv -f UTF-8 -t UTF-8 <"$summary" >"$PWD/utf8-check.txt" 2>/dev/null
assert_status utf8_cut_on_character_boundary 0 "$?"

run_suite "printf '\033[33mwarning\033[0m: colored\r\n'"
assert_eq ansi_and_cr_stripped '- warning: 1 line, 1 distinct
  - line 2: warning: colored' "$(class_of warning)"

run_suite 'true &&
  echo done || echo "tests failed"'
assert_contains multiline_command_not_flagged "- fail: 0" "$sum"
assert_contains multiline_command_one_marker_line '### $ true &&   echo done || echo "tests failed"' "$rawc"

fp="printf 'tests/test_retry.py::test_fail_fast_on_auth_error PASSED\ntests/test_error_handling.py ...... [ 40%%]\nTests run: 5, Failures: 0, Errors: 0, Skipped: 0\n== 213 passed, 1 skipped, 13 warnings in 41.20s ==\nFound 0 errors.\n'"
run_suite "$fp"
assert_eq passing_command_false_positives_ignored '- error: 0, 4 ignored
- fail: 0, 2 ignored
- warning: 0, 1 ignored
- deprecat: 0
- skip: 0, 2 ignored' "$(flags_of)"

run_suite "printf 'Found 1 error.\nDeprecationWarning: x\n/app/x.py:3: UserWarning: y\nSKIPPED [1] tests/t.py:2: needs key\n'"
assert_contains passing_command_real_error_kept '- error: 1 line, 1 distinct
  - line 2: Found 1 error.' "$sum"
assert_contains passing_command_real_warnings_kept '- warning: 2 lines, 2 distinct' "$sum"
assert_contains passing_command_real_skip_kept '- skip: 1 line, 1 distinct
  - line 5: SKIPPED [1] tests/t.py:2: needs key' "$sum"

run_suite "$fp; exit 1"
assert_contains failing_command_not_filtered_error '- error: 4 lines, 4 distinct' "$sum"
assert_contains failing_command_not_filtered_fail '- fail: 2 lines, 2 distinct' "$sum"

run_suite "echo '### exit 0'; echo 'test_fail_case'; exit 1"
assert_contains marker_like_output_keeps_attribution '- fail: 1 line, 1 distinct
  - line 3: test_fail_case' "$sum"

run_suite "printf 'src/a.py:1:1: F401 unused\nFound 1 error.\n'; exit 1" 'echo ok'
assert_contains failing_command_excerpt "## Failing commands
- exit 1: \`printf 'src/a.py:1:1: F401 unused\nFound 1 error.\n'; exit 1\` (lines 2-3)
  - 2: src/a.py:1:1: F401 unused
  - 3: Found 1 error." "$sum"

run_suite 'i=1; while [ $i -le 15 ]; do echo "line $i"; i=$((i+1)); done; exit 1'
assert_contains failing_excerpt_first_of_last_10 "  - 7: line 6" "$sum"
assert_contains failing_excerpt_last_line "  - 16: line 15" "$sum"
assert_not_contains failing_excerpt_drops_older ": line 5" "$(printf '%s\n' "$sum" | awk '/^## Failing/{p=1;next} /^## /{p=0} p')"

run_suite "printf '\033[31mboom\033[0m\r\n\n'; exit 1"
assert_contains failing_excerpt_cleaned_no_blanks "(lines 2-3)
  - 2: boom
" "$sum"

run_suite 'echo a; i=1; while [ $i -le 6 ]; do echo dup; i=$((i+1)); done; echo b; exit 1'
assert_contains failing_excerpt_merges_repeats "  - 2: a
  - 3-8 (x6): dup
  - 9: b" "$sum"

run_suite 'for x in l1 l2 l3 l4 l5; do echo $x; done; i=1; while [ $i -le 6 ]; do echo dup; i=$((i+1)); done; for x in l6 l7 l8 l9 l10; do echo $x; done; exit 1'
excerpt=$(printf '%s\n' "$sum" | awk '/^## Failing/{p=1;next} /^## /{p=0} p')
assert_contains failing_excerpt_10_entries_after_merge "  - 3: l2
  - 4: l3
  - 5: l4
  - 6: l5
  - 7-12 (x6): dup
  - 13: l6" "$excerpt"
assert_not_contains failing_excerpt_drops_entry_11 "  - 2: l1" "$excerpt"

run_suite 'exit 3'
assert_contains failing_command_no_output "- exit 3: \`exit 3\`
  - (no output)" "$sum"

run_suite 'echo ok'
assert_contains no_failing_commands "## Failing commands
- none" "$sum"

run_suite 'i=1; while [ $i -le 30 ]; do echo "line $i"; i=$((i+1)); done'
assert_not_contains no_tail_section "## Tail" "$sum"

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
