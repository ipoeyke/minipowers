#!/usr/bin/env bash
# Tests for skills/subagent-driven-development/scripts/task-brief.
set -u
. "$(dirname "$0")/lib.sh"

new_repo
out=$PWD/brief.md

# Run task-brief, set $status to its exit code and $brief to the file contents.
run_brief() {
  rm -f "$out"
  bash "$SCRIPTS/task-brief" "$1" "$2" "$out" >/dev/null 2>&1
  status=$?
  brief=$(cat "$out" 2>/dev/null)
}

# Characterization: behavior that must not change.

run_brief "$FIXTURES/plan-numbers.md" 1
assert_status task_1_exits_0 0 "$status"
assert_contains task_1_text_present "Text of task one." "$brief"
assert_not_contains task_10_not_matched_by_task_1 "Text of task ten." "$brief"

run_brief "$FIXTURES/plan-numbers.md" 10
assert_contains task_10_matches_itself "Text of task ten." "$brief"
assert_not_contains task_10_excludes_task_1 "Text of task one." "$brief"

expected_footer='---
Reminders: read each file once with the Read tool, not cat/sed via Bash.
Run only the Run: commands above; never the full suite or a bare runner
with no path. Fix rounds re-run only the covering tests. Nothing
you write, including commit messages, may mention the plan, spec, or task
numbers, except a Plan Amendment block applied verbatim to plan.md.'
run_brief "$FIXTURES/plan-numbers.md" 1
assert_eq reminders_follow_task "$expected_footer" "$(tail -n 6 "$out")"

run_brief "$FIXTURES/plan-numbers.md" 99
assert_status missing_task_exits_3 3 "$status"

# New behavior.

run_brief "$FIXTURES/plan-basic.md" 2
assert_status constraints_prepended_status 0 "$status"
assert_eq constraints_prepended "$(cat "$FIXTURES/brief-basic-task-2.md")" "$brief"

run_brief "$FIXTURES/plan-basic.md" 3
assert_eq last_task_stops_at_amendments "$(cat "$FIXTURES/brief-basic-task-3.md")" "$brief"
assert_not_contains last_task_excludes_amendments "Changed something." "$brief"

run_brief "$FIXTURES/plan-rule.md" 1
assert_contains rule_keeps_task_text "Text inside the task." "$brief"
assert_not_contains rule_ends_task "Text after the rule." "$brief"

run_brief "$FIXTURES/plan-fences.md" 1
assert_contains nested_fence_kept_whole '````
```
### Task 9: Hidden by the outer fence
```
````' "$brief"
assert_contains nested_fence_task_continues "Text after the fence." "$brief"
run_brief "$FIXTURES/plan-fences.md" 9
assert_status nested_fence_hides_heading 3 "$status"

run_brief "$FIXTURES/plan-fences.md" 8
assert_status tilde_fence_hides_heading 3 "$status"

printf '%s\n' '## Global Constraints  ' '' '- Kept.' '' '### Task 1: One' '' 'Body.' >"$PWD/plan-trailing.md"
run_brief "$PWD/plan-trailing.md" 1
assert_contains constraints_heading_trailing_space "- Kept." "$brief"

run_brief "$FIXTURES/plan-no-constraints.md" 1
assert_status plan_without_constraints_status 0 "$status"
assert_eq plan_without_constraints "### Task 1: Only

Body of the only task.

$expected_footer" "$brief"

finish
