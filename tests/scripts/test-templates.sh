#!/usr/bin/env bash
# Tests that every real prompt template renders from its scenario values.
set -u
. "$(dirname "$0")/lib.sh"

SDD=$ROOT/skills/subagent-driven-development
V=$FIXTURES/values
d=$(mktemp -d)
failures=0

# Render ROLE's template (file TEMPLATE) with the values file for SCENARIO.
check() {
  local role=$1 template=$2 scenario=$3 name status
  name=every_scenario_renders_$(printf '%s_%s' "$role" "$scenario" | tr '-' '_')
  bash "$SCRIPTS/render-prompt" "$SDD/$template" "$V/$role-$scenario.md" "$d/$role-$scenario.out" >"$d/log" 2>&1
  status=$?
  [ "$status" -eq 0 ] || failures=$((failures + 1))
  assert_status "$name" 0 "$status"
}

check implementer implementer-prompt.md heavy
check implementer implementer-prompt.md heavy-amendment
check implementer implementer-prompt.md light
check task-reviewer task-reviewer-prompt.md first
check task-reviewer task-reviewer-prompt.md rereview
check fixer fixer-prompt.md plain
check fixer fixer-prompt.md amendment
check final-reviewer code-reviewer.md round1
check final-reviewer code-reviewer.md round2

assert_eq every_scenario_renders 0 "$failures"

finish
