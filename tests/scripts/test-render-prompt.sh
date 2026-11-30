#!/usr/bin/env bash
# Tests for skills/subagent-driven-development/scripts/render-prompt.
set -u
. "$(dirname "$0")/lib.sh"

d=$(mktemp -d)
out=$d/out.md
errf=$d/err.txt

# Write a fenced template to $1 whose prompt body is stdin, indented four spaces.
wrap() {
  {
    printf '%s\n' '```' 'Subagent (general-purpose):' '  prompt: |'
    sed 's/^/    /'
    printf '%s\n' '```'
  } >"$1"
}

# Render TEMPLATE VALUES to $out; set $status, $stdout, $err and $got (the OUT file).
render() {
  rm -f "$out"
  stdout=$(bash "$SCRIPTS/render-prompt" "$1" "$2" "$out" 2>"$errf")
  status=$?
  err=$(cat "$errf")
  got=$([ -f "$out" ] && cat "$out"; true)
}

R=$FIXTURES/render

render "$R/basic.md" "$R/basic-values.md"
assert_status extracts_and_dedents_block_status 0 "$status"
assert_eq extracts_and_dedents_block 'Hello alpha
  two deeper
    six deeper
Body:
line one
line two
done' "$got"

printf '%s\n' 'inline [A] and' 'multi:' '[B]' 'end' | wrap "$d/t.md"
printf '%s\n' '=== A ===' 'x y' '=== B ===' 'one' '' 'three' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_eq substitutes_inline_and_multiline 'inline x y and
multi:
one

three
end' "$got"

printf '%s\n' 'X: [A]' 'Y: [OTHER]' | wrap "$d/t.md"
printf '%s\n' '=== A ===' 'a & b \1 \n / [OTHER]' '=== OTHER ===' 'o' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_eq values_substitute_literally 'X: a & b \1 \n / [OTHER]
Y: o' "$got"

printf '%s\n' '[P] and [Q]' 'again [P]' | wrap "$d/t.md"
: >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_status empty_values_reports_every_missing 3 "$status"
assert_contains empty_values_reports_P "P" "$err"
assert_contains empty_values_reports_Q "Q" "$err"
assert_eq empty_values_writes_nothing "" "$([ -f "$out" ] && echo written)"

printf '%s\n' 'uses [A]' | wrap "$d/t.md"
printf '%s\n' '=== A ===' 'a' '=== STRAY ===' 's' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_status unused_section_exits_3 3 "$status"
assert_contains unused_section_names_it STRAY "$err"
printf '%s\n' '=== A ===' 'a' '=== TIER ===' 'heavy' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_status tier_without_tier_lines_exits_0 0 "$status"

printf '%s\n' 'always' '[heavy] H line' '[light] L line' | wrap "$d/t.md"
printf '%s\n' '=== TIER ===' 'heavy' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_eq tier_heavy_keeps_heavy 'always
H line' "$got"
heavy_got=$got
printf '%s\n' '=== TIER ===' 'light' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_eq tier_light_keeps_light 'always
L line' "$got"
assert_eq tier_lines_select 'always
H line
--
always
L line' "$heavy_got
--
$got"
printf '%s\n' '=== TIER ===' 'medium' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_status tier_medium_exits_3 3 "$status"
: >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_status tier_missing_exits_3 3 "$status"

printf '%s\n' '[if PREV]' 'Read [PREV].' '[else PREV]' 'Read nothing.' '[end PREV]  ' '[if GONE]' 'Uses [ONLY_HERE]' '[end GONE]' 'tail' | wrap "$d/t.md"
printf '%s\n' '=== PREV ===' 'last.md' '=== GONE ===' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_status if_else_nonempty_status 0 "$status"
assert_eq if_else_nonempty_keeps_if_branch 'Read last.md.
tail' "$got"
if_got=$got
printf '%s\n' '=== PREV ===' '' '=== GONE ===' 'g' '=== ONLY_HERE ===' 'h' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_eq if_else_empty_keeps_else_branch 'Read nothing.
Uses h
tail' "$got"
assert_eq if_else_branches 'Read last.md.
tail
--
Read nothing.
Uses h
tail' "$if_got
--
$got"

printf '%s\n' '[if NOPE]' 'x' '[end NOPE]' | wrap "$d/t.md"
: >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_status undefined_if_name_exits_3 3 "$status"
assert_contains undefined_if_name_named NOPE "$err"

printf '%s\n' '=== K ===' 'k' >"$d/v.md"
printf '%s\n' '[if K]' 'x [K]' | wrap "$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status unbalanced_markers_exit_3 3 "$status"
printf '%s\n' 'x [K]' '[end K]' | wrap "$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status unbalanced_stray_end_exits_3 3 "$status"
printf '%s\n' '[if K]' '[end J]' 'x [K]' | wrap "$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status unbalanced_mismatched_name_exits_3 3 "$status"

printf '%s\n' '=== K ===' 'k' >"$d/v.md"
printf '%s\n' 'x [K]' '      [if K]' | wrap "$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status indented_marker_exits_3 3 "$status"
assert_contains indented_marker_names_line "malformed marker line" "$err"
printf '%s\n' 'x [K]' '      [heavy] foo' | wrap "$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status indented_tier_line_exits_3 3 "$status"
assert_contains indented_tier_line_names_line "malformed marker line" "$err"
printf '%s\n' 'x [K]' '[if  K]' | wrap "$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status malformed_marker_exits_3 3 "$status"
assert_contains malformed_marker_names_line "malformed marker line" "$err"
printf '%s\n' '=== K ===' 'k' >"$d/v.md"
printf '%s\n' '[if K]' 'a' '[else]' 'b' '[end K]' | wrap "$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status nameless_else_exits_3 3 "$status"
assert_contains nameless_else_names_line "malformed marker line" "$err"
printf '%s\n' '[if]' 'a' '[end]' | wrap "$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status nameless_if_end_exits_3 3 "$status"
assert_contains nameless_if_end_names_line "malformed marker line" "$err"
for tier in heavy light; do
  printf '%s\n' "[$tier]" 'x' | wrap "$d/t.md"
  render "$d/t.md" "$d/v.md"
  assert_status "bare_${tier}_prefix_exits_3" 3 "$status"
  assert_contains "bare_${tier}_prefix_names_line" "malformed marker line" "$err"
done
printf '%s\n' 'a [if K] b' | wrap "$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status midline_marker_not_a_use 3 "$status"
assert_contains midline_marker_names_unused "sections not used by the template: K" "$err"

printf '%s\n' '=== K ===' 'k' '=== J ===' 'j' >"$d/v.md"
printf '%s\n' '[if K]' '[if J]' 'x' '[end J]' '[end K]' | wrap "$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status nested_markers_exit_3 3 "$status"

printf '%s\n' 'uses [A]' | wrap "$d/t.md"
printf '%s\n' '=== A ===' 'one' '=== A ===' 'two' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_status duplicate_section_exits_3 3 "$status"
assert_contains duplicate_section_named A "$err"

printf '%s\n' '[A]' '[B]' | wrap "$d/t.md"
printf '%s\n' '=== A ===' 'first' '=== A === x' 'still first' '=== B ===' 'b' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_eq header_with_trailing_text_is_value 'first
=== A === x
still first
b' "$got"

printf '%s\n' '[A]' '[B]' 'end' | wrap "$d/t.md"
printf '%s\n' '=== A ===' '' '' 'top' '' 'bottom' '' '' '=== B ===' '' '' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_eq value_blank_lines_trimmed 'top

bottom

end' "$got"

printf '%s\n' 'a[E]b' | wrap "$d/t.md"
printf '%s\n' '=== E ===' >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_eq empty_section_substitutes_empty 'ab' "$got"

printf '%s\n' '# no fence here' 'prompt: |' '  text' >"$d/t.md"
: >"$d/v.md"
render "$d/t.md" "$d/v.md"
assert_status no_prompt_block_exits_3 3 "$status"
printf '%s\n' '```' 'Subagent:' '  description: x' '```' >"$d/t.md"
render "$d/t.md" "$d/v.md"
assert_status no_prompt_line_exits_3 3 "$status"

bash "$SCRIPTS/render-prompt" "$R/basic.md" "$R/basic-values.md" >/dev/null 2>&1
a=$?
bash "$SCRIPTS/render-prompt" "$d/nope.md" "$R/basic-values.md" "$out" >/dev/null 2>&1
b=$?
bash "$SCRIPTS/render-prompt" "$R/basic.md" "$d/nope.md" "$out" >/dev/null 2>&1
c=$?
assert_eq usage_exits_2 "2 2 2" "$a $b $c"

render "$R/basic.md" "$R/basic-values.md"
assert_eq prints_wrote_line "wrote $out: 7 lines" "$stdout"
assert_eq output_ends_with_newline "yes" "$([ -z "$(tail -c1 "$out")" ] && echo yes)"

finish
