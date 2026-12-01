# Token Cuts Implementation Plan

Execute with minipowers:subagent-driven-development.

**Tier:** heavy

**Goal:** Cut the tokens subagent-driven-development spends on prompts and
working files, and cap full-suite runs at two per cycle, without removing
a review check.

**Architecture:** Two new bash scripts (`render-prompt`, `run-suite`) and a
rewritten `task-brief` carry all new logic, covered by a new plain-bash
test harness under `tests/`. The four dispatch templates are restructured
so `render-prompt` can fill them, and `SKILL.md` is rewritten to dispatch
through rendered files, check pre-existing failures one at a time at BASE,
and read fix-range diffs first in re-reviews.

**Tech Stack:** bash 3.2, POSIX awk, git, Markdown.

## Files that change

- Create `tests/run`: runs every `tests/scripts/test-*.sh`, exits 1 if any fails.
- Create `tests/scripts/lib.sh`: shared assertions and temp-repo setup for all test files.
- Create `tests/scripts/test-task-brief.sh`, `test-run-suite.sh`, `test-render-prompt.sh`, `test-templates.sh`: one test file per script, plus one for the real templates.
- Create `tests/scripts/fixtures/`: plans, expected briefs, templates, and values files the tests read.
- Modify `skills/subagent-driven-development/scripts/task-brief`: Global Constraints prefix, heading-level task end, opener-tracked fences.
- Create `skills/subagent-driven-development/scripts/run-suite`: runs suite commands, writes raw output and a mechanical summary.
- Create `skills/subagent-driven-development/scripts/render-prompt`: fills a template's prompt block from a values file.
- Modify `skills/subagent-driven-development/implementer-prompt.md`, `task-reviewer-prompt.md`, `fixer-prompt.md`, `code-reviewer.md`: render-ready prompt blocks, new inputs, no Strengths.
- Modify `skills/subagent-driven-development/SKILL.md`: controller process.
- Modify `skills/subagent-driven-development/pr-template.md`: Review and Test lines.
- Modify `skills/writing-plans/SKILL.md`: Test Commands sentence.
- Modify `ARCHITECTURE.md`, `README.md`: living docs.
- Modify `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`: version.

## Risks

- **Template conversion drops or alters a review rule** (Task 4, the
  riskiest: four long prompts are restructured by hand, and a lost rule
  fails silently). Threatens every existing reviewer and fixer check.
  Pinned partly by `test-templates.sh::every_scenario_renders` (Task 4),
  which catches name drift; rule loss is left to the task review, which
  must compare old and new prompt text section by section.
- **Templates and SKILL.md disagree on placeholder names** (Tasks 4 and
  5). Every dispatch would exit 3. Pinned by
  `test-templates.sh::every_scenario_renders` (Task 4), whose values
  fixtures are the contract Task 5 documents, and by the stale-name grep
  in Proof.
- **`task-brief` rewrite changes output for plans that worked before**
  (Task 1). Pinned by `test-task-brief.sh::task_10_not_matched_by_task_1`,
  `::reminders_follow_task`, and `::missing_task_exits_3` (Task 1).
- **Values containing `&`, `\`, `/`, or `[NAME]` are corrupted or
  re-substituted** (Task 3). Pinned by
  `test-render-prompt.sh::values_substitute_literally` (Task 3).
- **A failing suite command stops later ones, or loses its exit code**
  (Task 2). Pinned by `test-run-suite.sh::failing_command_does_not_stop_later`
  (Task 2).
- **Portability: GNU-only awk or bash 4 syntax passes on Linux and breaks
  on macOS** (Tasks 1-3). Pinned by running `tests/run` under `/bin/bash`
  3.2 with BSD awk on macOS (Proof).
- **Unnamed input classes:** empty values file
  (`test-render-prompt.sh::empty_values_reports_every_missing`), duplicate
  section (`::duplicate_section_exits_3`), header-like line with trailing
  text (`::header_with_trailing_text_is_value`), unbalanced or nested
  conditional markers (`::unbalanced_markers_exit_3`,
  `::nested_markers_exit_3`), template with no prompt block
  (`::no_prompt_block_exits_3`), run-suite with no command
  (`test-run-suite.sh::usage_exits_2`), plan without Global Constraints
  (`test-task-brief.sh::plan_without_constraints`), heading inside a tilde
  fence (`::tilde_fence_hides_heading`).

## Proof

- `bash tests/run` under `/bin/bash` (3.2) on macOS: every test file passes.
- `bash -n` on `task-brief`, `run-suite`, `render-prompt`, `tests/run`, and
  every `tests/scripts/*.sh`: no syntax errors.
- Stale-name grep returns nothing:
  `grep -rnE 'FINDINGS_FILE|FIX_ROUND_BLOCK|GLOBAL_CONSTRAINTS|review-findings-|fix-report-round|task-N-review\.md|Tier-Specific Values|### Strengths' skills README.md ARCHITECTURE.md`
- Manual: read each rewritten template beside its `d2b3e8b` version and
  confirm every rule survives or was removed by a spec decision.

## Global Constraints

- Scripts run on bash 3.2 (macOS default): no associative arrays,
  `mapfile`, `${var,,}`, `;&`, or `|&`.
- awk is POSIX awk and must run on BSD awk (macOS) and GNU awk: no
  `gensub`, `asort`, `length(array)`, `\<`/`\>`, or `--re-interval`.
- No new dependencies. Lint is `bash -n`; `shellcheck` is not installed
  and is not added.
- Scripts are invoked as `bash <path>`, never executed directly: plugin
  packagers can strip exec bits.
- Exit codes: 0 success; 2 usage error or missing input file; 3 content
  error (task not found, bad template, bad values); `run-suite` uses 1
  when any suite command failed.
- Templates are the only source of subagent rules. `render-prompt` and
  `run-suite` contain no rule text; `task-brief` keeps only its existing
  Reminders footer.
- Placeholder names match `[A-Z][A-Z0-9_]*`. `PRE_EXISTING` is the name
  for the spec's `[BASELINE]` value in every template, so the list has
  one name.
- Working-file names: `task-N-review-round-K.md`, `final-review-round-K.md`,
  `task-N-fix-round-K.md`, `final-fix-round-K.md`,
  `escalation-review-round-K.md`, `escalation-fix-round-K.md`,
  `prompt-<role>-<key>.md` and `prompt-<role>-<key>-values.md`, K from 1.
- Nothing outside `docs/changes/` names the spec, plan, task numbers, or
  decision numbers.
- Writing: plain dash `-`, never an em dash; no filler intensifiers
  ("genuinely", "really"); rules stated once, without shouted capitals.
- Commits: one Conventional Commits subject line, no body, then the
  trailer line.

---

### Task 1: Test harness and task-brief rewrite

**Files:**
- Create: `tests/run`
- Create: `tests/scripts/lib.sh`
- Create: `tests/scripts/test-task-brief.sh`
- Create: `tests/scripts/fixtures/plan-basic.md`, `plan-no-constraints.md`, `brief-basic-task-2.md`, `brief-basic-task-3.md`
- Modify: `skills/subagent-driven-development/scripts/task-brief`
- Modify: `README.md` (new `## Development` section after `## Install`)
- Modify: `ARCHITECTURE.md` (codemap: `task-brief` line; new `tests` entry; out-of-scope line)

**Interfaces:**
- Produces `tests/run`: no arguments; runs each `tests/scripts/test-*.sh`
  with `bash`, in name order; prints `PASS <file>` or `FAIL <file>` per
  file; exits 1 if any failed, else 0.
- Produces `tests/scripts/lib.sh`, sourced by every test file, defining:
  - `ROOT` (repository root, absolute), `SCRIPTS`
    (`$ROOT/skills/subagent-driven-development/scripts`), `FIXTURES`
    (`$ROOT/tests/scripts/fixtures`).
  - `new_repo`: creates a `mktemp -d` directory, runs `git init -q`
    there with a local user name and email, `cd`s into it.
  - `assert_eq LABEL EXPECTED ACTUAL`, `assert_contains LABEL NEEDLE
    HAYSTACK`, `assert_not_contains LABEL NEEDLE HAYSTACK`,
    `assert_status LABEL EXPECTED_CODE ACTUAL_CODE`: each prints
    `ok - LABEL` or `not ok - LABEL` with expected and actual, and
    counts failures.
  - `finish`: prints the pass and fail counts, exits 1 if any failed.
- `task-brief PLAN_FILE TASK_NUMBER [OUTFILE]`: CLI, exit codes, and the
  `wrote <out>: <n> lines` line are unchanged.

**Tests** (`tests/scripts/test-task-brief.sh`; fixtures hand-written,
expected briefs as literal files):
- `constraints_prepended`: Task 2 of `plan-basic.md` yields exactly
  `brief-basic-task-2.md`: the `## Global Constraints` section, a blank
  line, Task 2's text, the Reminders footer. Red: current script omits
  the constraints.
- `last_task_stops_at_amendments`: Task 3 (last) yields exactly
  `brief-basic-task-3.md`, with no `## Amendments` heading or entry.
  Red: current script runs to end of file.
- `rule_ends_task`: a `---` line outside a fence after a task ends it;
  text after the rule is absent. Red: current script keeps it.
- `nested_fence_hides_heading`: Task 1 holds a four-backtick fence
  containing a three-backtick line and a `### Task 9` line; Task 1's
  brief contains the whole fence, and `task-brief plan 9` exits 3. Red:
  the parity toggle flips on the inner fence and finds Task 9.
- `tilde_fence_hides_heading`: a `### Task 8` line inside a `~~~` fence
  is not a task; `task-brief plan 8` exits 3. Red: current script ignores
  tilde fences.
- `plan_without_constraints`: `plan-no-constraints.md` Task 1 yields the
  task text and footer only, exit 0. Red: none on the current script;
  guards the new prefix logic against requiring the section.
- Characterization tests, written before the rewrite and green on the
  current script; each fails for a named regression:
  `task_10_not_matched_by_task_1` (a prefix match would pull Task 10
  into Task 1), `reminders_follow_task` (footer moved or dropped),
  `missing_task_exits_3` (exit code changed).

**Requirements:**
- Constraints section: from the first `## Global Constraints` line
  outside a fence (exact text, case-sensitive) to the next heading of
  level 1 or 2 or a `---` line outside a fence, excluding that ending
  line, with trailing blank lines removed. Absent section: no prefix.
- Task text: from the `Task N` heading (any level, outside a fence) to
  the next heading of the same or higher level, or a `---` line, outside
  a fence. The `Task N` match keeps today's rule: `^#+[ \t]+Task[ \t]+N`
  followed by a non-digit or end of line.
- Fences: a line starting with three or more backticks, or three or more
  tildes, opens a fence; it closes on a line of only the same character,
  at least as many, optionally followed by whitespace.
- README `## Development`: one paragraph and the command `bash tests/run`.
- ARCHITECTURE.md: `task-brief` line says it writes the plan's Global
  Constraints and one task's text; new codemap entry `tests` (plain bash
  tests for the SDD scripts, run by `tests/run`) placed after `hooks`;
  remove nothing else.

**Run:** `bash tests/scripts/test-task-brief.sh`

### Task 2: run-suite

**Files:**
- Create: `skills/subagent-driven-development/scripts/run-suite`
- Create: `tests/scripts/test-run-suite.sh`
- Modify: `ARCHITECTURE.md` (codemap scripts list: add `run-suite`)

**Interfaces:**
- Consumes: `lib.sh` from Task 1.
- Produces `run-suite RAW_OUT CMD [CMD...]`:
  - Runs each CMD with `bash -c` from `git rev-parse --show-toplevel`,
    in order, stdout and stderr combined; a failing CMD does not stop
    later ones.
  - Truncates RAW_OUT first; per command appends `### $ <CMD>`, its
    output, `### exit <code>`.
  - Summary path: RAW_OUT with a trailing `.txt` replaced by
    `-summary.md`, else RAW_OUT plus `-summary.md`.
  - Prints `wrote <RAW_OUT>: <n> lines; summary <SUMMARY>; <f> of <m> commands failed`.
  - Exit 0 all commands exited 0; 1 any failed; 2 fewer than two
    arguments or RAW_OUT's directory missing.

**Summary format (binding: the final reviewer template reads it by
these headings):**

````
# Suite summary

## Commands
- exit <code>: `<CMD>`

Raw output: <RAW_OUT>, <n> lines.

## Flags
- warning: <count> (lines <l1>, <l2>, ...)
- deprecat: <count> (lines ...)
- error: <count> (lines ...)
- fail: <count> (lines ...)
- skip: <count> (lines ...)

## Tail
~~~~
<last 20 lines of RAW_OUT>
~~~~
````

A class with no hits reads `- <class>: 0`. Line numbers are RAW_OUT
line numbers, at most 50 per class, then ` and <k> more` inside the
parentheses. Matching is a case-insensitive substring per line; a line
may count in several classes; `### $ ` and `### exit ` marker lines are
never matched.

**Tests** (`tests/scripts/test-run-suite.sh`, each in `new_repo`):
- `all_pass_exits_0`: `true` and `echo ok`: exit 0; RAW holds both
  marker pairs with `### exit 0`.
- `failing_command_does_not_stop_later`: `false` then `echo after`: exit
  1; RAW holds `### exit 1` then `after` and `### exit 0`.
- `raw_is_truncated`: RAW pre-filled with `stale` no longer holds it.
- `summary_path_from_txt` and `summary_path_without_txt`: `x.txt` gives
  `x-summary.md`; `x.log` gives `x.log-summary.md`.
- `flags_counted_with_line_numbers`: a command printing `Warning: a`,
  `DeprecationWarning: b`, `1 skipped`, `error-free` gives the literal
  Flags block, with `DeprecationWarning` counted under both `warning` and
  `deprecat`, and the `### $ printf ... error-free ...` marker line not
  counted.
- `flag_line_numbers_capped_at_50`: 60 warning lines give 50 numbers and
  ` and 10 more`.
- `tail_is_last_20_lines`: 30 numbered output lines give a Tail block of
  RAW's last 20 lines, literal.
- `runs_from_repo_root`: invoked from a subdirectory, `pwd` output is the
  repo root.
- `shell_syntax_preserved`: `printf '%s\n' "a b" | tr a-z A-Z` writes `A B`.
- `usage_exits_2`: no arguments, and RAW with no CMD, each exit 2.

Red phase for every test: script does not exist.

**Requirements:** ARCHITECTURE.md scripts list gains: `run-suite` runs
the full suite's commands and writes the raw output plus a mechanical
summary.

**Run:** `bash tests/scripts/test-run-suite.sh`

### Task 3: render-prompt

**Files:**
- Create: `skills/subagent-driven-development/scripts/render-prompt`
- Create: `tests/scripts/test-render-prompt.sh`
- Create: `tests/scripts/fixtures/render/` (small templates and values files)
- Modify: `ARCHITECTURE.md` (codemap scripts list: add `render-prompt`; new invariant)

**Interfaces:**
- Consumes: `lib.sh` from Task 1.
- Produces `render-prompt TEMPLATE VALUES OUT`:
  - Prompt block: the template's first fenced block; its lines after the
    first line matching `^[ \t]*prompt: \|[ \t]*$`, up to the closing
    fence; up to four leading spaces removed from each line.
  - Values: a header line matches exactly `^=== [A-Z][A-Z0-9_]* ===$`; a
    section runs to the next header or end of file; leading and trailing
    blank lines removed. Any other line, including `=== NAME === x`, is
    value text.
  - Tier lines: after the dedent, a line starting `[heavy] ` or
    `[light] ` is kept with the prefix removed when `TIER` equals that
    tier, else dropped.
  - Conditional markers, alone on a line after the dedent (trailing
    whitespace allowed): `[if NAME]`, optional `[else NAME]`,
    `[end NAME]`. The if-branch is kept when NAME's value is non-empty,
    the else-branch when it is empty; marker lines are removed. The else
    form is needed because an empty `REVIEW_FILE_PREV` selects the
    first-review read line.
  - Substitution: single pass over the kept text, literal; substituted
    text is never re-scanned. No awk `-v`, `sub`, `gsub`, or `sed` with
    a value as replacement.
  - Writes OUT, prints `wrote <OUT>: <n> lines`.
- Exit 3, listing every offending name on stderr, when:
  - a placeholder in the kept text has no section;
  - a section's name appears nowhere in the prompt block, kept or
    dropped, except `TIER`, which is always allowed;
  - an `[if NAME]` names an undefined section;
  - tier lines exist and `TIER` is not `heavy` or `light`;
  - markers are unbalanced or nested, or a section is defined twice;
  - the template has no fenced block with a `prompt: |` line.
- Exit 2: not three arguments, or TEMPLATE or VALUES missing.

**Tests** (`tests/scripts/test-render-prompt.sh`; red phase for all:
script does not exist):
- `extracts_and_dedents_block`: header lines above `prompt: |` and text
  after the closing fence are absent; four-space indent removed, deeper
  indent kept beyond four.
- `substitutes_inline_and_multiline`: an inline `[A]` and a multi-line
  `[B]` render literally.
- `values_substitute_literally`: value `a & b \1 \n / [OTHER]` appears
  verbatim, and `[OTHER]` stays literal although `OTHER` is defined and
  used elsewhere.
- `empty_values_reports_every_missing`: an empty VALUES file exits 3
  naming each placeholder.
- `unused_section_exits_3`: a section no template line names exits 3
  naming it; `TIER` on a template without tier lines exits 0.
- `tier_lines_select`: `TIER` heavy keeps heavy lines unprefixed and
  drops light; light the reverse; missing or `medium` exits 3.
- `if_else_branches`: non-empty value keeps the if-branch, empty keeps
  the else-branch; a placeholder only in the dropped branch needs no
  section.
- `undefined_if_name_exits_3`, `unbalanced_markers_exit_3`,
  `nested_markers_exit_3`, `duplicate_section_exits_3`.
- `header_with_trailing_text_is_value`: `=== A === x` is part of the
  previous value.
- `value_blank_lines_trimmed` and `empty_section_substitutes_empty`.
- `no_prompt_block_exits_3`; `usage_exits_2` (wrong count, missing file).
- `prints_wrote_line`: stdout is `wrote <OUT>: <n> lines` with the
  rendered line count.

**Requirements:** ARCHITECTURE.md scripts list gains: `render-prompt`
fills a template's prompt block into a workspace file. New invariant in
that entry: **Invariant:** templates are the only source of subagent
rules; `render-prompt` holds none.

**Run:** `bash tests/scripts/test-render-prompt.sh`

### Task 4: Render-ready templates

**Files:**
- Modify: `skills/subagent-driven-development/implementer-prompt.md`
- Modify: `skills/subagent-driven-development/task-reviewer-prompt.md`
- Modify: `skills/subagent-driven-development/fixer-prompt.md`
- Modify: `skills/subagent-driven-development/code-reviewer.md`
- Create: `tests/scripts/test-templates.sh`
- Create: `tests/scripts/fixtures/values/` (one values file per scenario below)

**Interfaces:**
- Consumes: `render-prompt` (Task 3), `lib.sh` (Task 1).
- Produces the placeholder contract Task 5 documents. Per role, names
  required on the kept text, with conditionals:
  - **implementer:** `TIER`; heavy `TASK` (`Task N: <name>`); light
    `PLAN_PATH`; `BRIEF_FILE`, `CONTEXT`, `PRE_EXISTING`, `DIRECTORY`,
    `TRAILER`, `REPORT_FILE`; `[if AMENDMENT]` block using `AMENDMENT`
    and `PLAN_PATH`.
  - **task-reviewer:** `BRIEF_FILE`, `REPORT_FILE` (implementer's
    report), `DIFF_FILE`, `DIFF_RANGE`, `EXTRA_CONSTRAINTS`,
    `REVIEW_FILE`; `[if REVIEW_FILE_PREV]` re-review block using `N`,
    `REVIEW_FILE_PREV`, `FIX_REPORT_FILE`, `FULL_DIFF_FILE`, `BASE_SHA`,
    `HEAD_SHA`, with `[else]` holding the first-review read line;
    `[if UPHELD_REBUTTALS]` block.
  - **fixer:** `N`, `DIRECTORY`, `SELECTION`, `REVIEW_FILE` (findings to
    fix), `REQUIREMENTS_FILE`, `REPORT_FILE` (this round's fix report),
    `TEST_COMMANDS`, `PRE_EXISTING`, `TRAILER`; `[if AMENDMENT]` block
    using `AMENDMENT` and `PLAN_PATH`; `[if UPHELD_REBUTTALS]` block.
  - **final-reviewer:** `DESCRIPTION`, `SPEC_FILE`, `PLAN_FILE`,
    `REVIEW_POLICY`, `DIFF_FILE`, `DIFF_RANGE`, `SUITE_SUMMARY_FILE`,
    `SUITE_RAW_FILE`, `PRE_EXISTING`, `CHANGED_FILES`, `MINORS`,
    `REVIEW_FILE`; `[if REVIEW_FILE_PREV]` re-review block using `N`,
    `REVIEW_FILE_PREV`, `FIX_REPORT_FILE`, `FULL_DIFF_FILE`, `BASE_SHA`,
    `HEAD_SHA`, `SUITE_SHA`, with `[else]` holding `INTRODUCED` and the
    first-review read line; `[if UPHELD_REBUTTALS]` block.

**Tests** (`tests/scripts/test-templates.sh`):
- `every_scenario_renders`: `render-prompt` exits 0 for each pair:
  implementer heavy, heavy with amendment, light; task-reviewer first,
  re-review with upheld rebuttals; fixer plain, with amendment and upheld
  rebuttals; final-reviewer round 1, round 2. Catches any placeholder a
  template uses that the documented set lacks, and any documented name a
  template dropped. Red: the current templates exit 3 (unfilled
  `[WHAT]`, `[FIX_ROUND_BLOCK]`, and others).

**Requirements:**
- Every template: keep the first fenced block's `Subagent`,
  `description`, and `model` header lines; move the Fix Round and Plan
  Amendment text, today in separate fences, inline into the prompt block
  inside their conditionals; rewrite the notes outside the block to list
  the role's names with their meaning; every bracketed slot in the prompt
  block is a named placeholder or plain text.
- implementer: Tier-Specific Values table becomes paired `[heavy]` and
  `[light]` lines in place; Baseline section becomes Known pre-existing
  failures: `[PRE_EXISTING]` plus the rule that a red test, lint, or
  type error you did not cause and that is not listed is reported as a
  concern (name, one-line failure) and not fixed; report is written once
  (drop "fix rounds append to it").
- task-reviewer: inputs as above, with the primary inputs read first in
  the order previous review, fix report, fix diff on a re-review, and
  brief, report, diff on a first review; consult-on-demand inputs
  (`FULL_DIFF_FILE` to grep each prior finding's Also-at sites and read
  fix-touched files in full, `BRIEF_FILE`, `REPORT_FILE`) opened only to
  check a named point; `[EXTRA_CONSTRAINTS]` replaces
  `[GLOBAL_CONSTRAINTS]` and is described as constraints not in the
  brief, or none; no Strengths section; upheld-rebuttals block says not
  to re-raise them without new evidence.
- fixer: writes `[REPORT_FILE]` under a `Fix round [N]` heading instead
  of appending; "test change pending" entries go in that file.
- final-reviewer:
  - Reads `[SUITE_SUMMARY_FILE]` and opens `[SUITE_RAW_FILE]` at every
    flagged line before reporting suite noise or failures; failures and
    noise are findings unless `[PRE_EXISTING]` lists them.
  - First review: each `[INTRODUCED]` item is filed as a finding.
  - Re-review: states the suite output was taken at `[SUITE_SHA]`,
    before these fixes, and to judge fix commits by the fixer's scoped
    verification; a fix with no scoped evidence for code it changed is a
    finding. Inputs and read order as for the task reviewer, with
    `SPEC_FILE`, `PLAN_FILE`, `FULL_DIFF_FILE`, and the suite files as
    consult-on-demand.
  - Findings append to `[REVIEW_FILE]` as it works, holding the full
    Output Format; Reviewed must list every file in `[CHANGED_FILES]`.
  - Final message is only Declined to judge, Assessment, and the path.
  - No Strengths section.
- Remove nothing else: every other rule stays, worded as today.

**Run:** `bash tests/scripts/test-templates.sh`

### Task 5: Controller process and docs

**Files:**
- Modify: `skills/subagent-driven-development/SKILL.md`
- Modify: `skills/subagent-driven-development/pr-template.md:30-31`
- Modify: `skills/writing-plans/SKILL.md:99-100`
- Modify: `ARCHITECTURE.md` (Cross-cutting: Artifacts, Test runs)
- Modify: `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`

**Interfaces:**
- Consumes: the placeholder contract and file names from Task 4,
  `render-prompt` (Task 3), `run-suite` (Task 2), `task-brief` (Task 1).

**Tests:** none: Markdown and version strings have no behavior of their
own. Verified by the stale-name grep in Proof and by reading.

**Requirements** (SKILL.md, by section):
- **Process diagram:** kickoff node reads "reset workspace, toolchain
  check".
- **Kickoff:** step 4 becomes the toolchain check: one test file, plus
  lint and type-check scoped to the existing files in the plan's Files
  that change list, whole-repo only where the tool takes no paths. The
  test file is the first existing test file in that list, else the
  existing test file closest in the tree to the first listed source
  file; with no tests, skip. Record the result or the skip under
  `Toolchain` in the ledger. Commands come from the plan's Proof and
  `Run:` lines and the project's documented commands.
- **New section, Pre-existing failures** (after Handling Implementer
  Status): a red test, lint, or type error a subagent reports it did not
  cause, and every failure in a full run, is checked by running only that
  test, or that file's lint or type-check, in
  `git worktree add "$(mktemp -d)/base" <BASE>`, removed after; outside
  the working tree so test discovery never collects it. Record
  `pre-existing` or `introduced` under `Pre-existing` in the ledger
  before dispatching the review. `PRE_EXISTING` is that list, or `none`.
- **Dispatching (all roles):** get the workspace from
  `bash scripts/sdd-workspace`; write the values file
  `prompt-<role>-<key>-values.md`; run
  `bash scripts/render-prompt <template> <values> <prompt-<role>-<key>.md>`;
  dispatch with description and model set per Model Selection and the
  prompt "Read `<path>` in full with the Read tool, then follow it."
  Keys: `task-N`, `task-N-round-K`, `final-round-K`,
  `escalation-round-K`, `plan`. Describe each role's values by the
  Task 4 contract, round-dependent ones included.
- **Handling Implementer Status, Light Escalation, Task Review, Handling
  Findings, Re-review Rounds:** new file names per Global Constraints;
  fix reports one per round; a "test change pending" follow-up appends to
  that round's fix report; re-review primary diff from
  `bash scripts/review-package PREV_HEAD HEAD`, plus a fresh
  `review-package BASE HEAD` as `FULL_DIFF_FILE`; `UPHELD_REBUTTALS`
  carries every rebuttal the controller upheld, one line each (finding
  title, why upheld); round 2 onward `CHANGED_FILES` is the fix range's
  files plus every prior finding's Also-at files, and a Reviewed list
  missing one is re-dispatched for exactly those.
- **Final Review:**
  - Step 3: `bash scripts/run-suite <workspace>/full-suite-<head7>.txt <cmd>...`,
    each command in its runner's quiet mode where it has one; exit 1 is
    input, not a stop.
  - BASE-check every failure per Pre-existing failures; list the
    `introduced` ones as `INTRODUCED` for round 1, where each becomes a
    finding.
  - Steps 5-6: dispatch via render-prompt with the new names.
  - Step 7: one run after the loop converges, only if fix rounds changed
    code. A failure there that the BASE check marks `introduced` becomes
    a finding for one more fix round whose fixer reruns only the failing
    and covering tests; no further full run; the PR's Validation states
    the last full run preceded the final fix and names the tests rerun.
- **Durable Progress:** ledger gains `Toolchain` and `Pre-existing`
  headings.
- **pr-template.md:** Review line: "round 1 on the full diff, later
  rounds on the fix range plus the prior findings' sibling sites". Test
  line guidance: when the last full run preceded the final fix, say so
  and name the tests rerun since.
- **writing-plans:** "the controller runs it once before the final
  review" becomes "the controller runs it at most twice, around the
  final review".
- **ARCHITECTURE.md:** Artifacts paragraph: subagents receive their
  prompts as files too. Test runs paragraph: the controller runs the full
  suite at most twice per cycle and checks pre-existing failures one at a
  time at BASE.
- **Version:** 0.5.0 to 0.6.0 in both manifests.

**Run:** the stale-name grep in Proof.

## Amendments

- Task 3: `render-prompt` also exits 3, naming the line, when a prompt line's whitespace-trimmed form starts with `[if `, `[else `, `[end `, `[heavy] ` or `[light] ` but the line is not a valid column-0 marker or tier line, and only whole marker lines count as a use of their NAME. Why: an indented or malformed marker otherwise renders both branches and the marker text with exit 0, and the templates nest markers under list items. Ruling: the human approved the fix during the Task 3 review.
- Task 3: the malformed-marker check also covers a marker word with no name or space after it: `[if]`, `[else]`, `[end]`, `[heavy]`, `[light]`, or a marker word followed by end of line. Why: the first entry listed only prefixes ending in a space, so a nameless `[else]` or an empty `[heavy]` line still rendered literally with exit 0. Ruling: within the human's Task 3 ruling that any marker-like line not a valid column-0 marker exits 3.
- Task 4: in the task reviewer template, the rule "read a changed file separately only when a hunk you must judge is cut off" applies to first reviews only; on a re-review the reviewer reads each fix-touched file in full. Why: on a re-review the two rules contradicted each other, and reading fix-touched files in full is how a re-reviewer checks the code around a fix. Ruling: the human chose this scope during the Task 4 review.
- Task 5: the BASE check runs in place, not in a worktree: with a clean tree (`git status --porcelain` empty), the controller runs `git switch --detach <BASE>`, runs only the failing test or that file's lint or type-check, and returns with `git switch -`. BASE is the SHA recorded at Kickoff. A failure is `pre-existing` only when the same test fails the same way at BASE; anything else is `introduced`. Why: a fresh worktree lacks gitignored dependencies and an editable install still imports the main checkout's code, so either could mark an introduced failure pre-existing. Ruling: the human chose the in-place check during the Task 5 review; spec decision 2 corrected in the same commit.
- Task 5: `PRE_EXISTING` holds only the ledger entries marked `pre-existing`, or `none`, never `introduced` ones; when `git diff --name-only <BASE>..HEAD` touches a dependency manifest, lockfile, or build config, the BASE check is skipped and each failure is recorded `introduced`; and the template notes are the single definition of every dispatch value, with SKILL.md naming only where the controller gets each. Why: the full list excused introduced failures to every subagent; an in-place switch keeps the branch's installed dependencies, so a failure caused by a dependency change reproduces at BASE; and values defined in two places drifted three times during review. Ruling: the human chose all three during the Task 5 review; spec decisions 2 and 13a corrected in the same commit.
- Task 1: the Files list named an edit to `ARCHITECTURE.md`'s out-of-scope line; none was made or needed, because `tests/` got its own codemap entry instead. Why: the plan over-listed the file's sections. Ruling: none; recorded at the final review.
- Task 5: prompt keys differ from spec decision 13: `task-N` is the heavy implementer's first dispatch, and `task-N-round-K` is a task review or fix round with K equal to the K in the matching review and fix file names (K is 1 for the first review); `final-round-K` and `escalation-round-K` follow the same rule. Why: one K across prompt, review and fix files, so a reader can pair them. Ruling: none; recorded at the final review.
- Final review: the fix round that follows a red step 7 run takes the next K (that of the review file the controller writes) for its fixer `N`, key, and fix report, and it counts toward the three-round stop. Why: neither the spec nor the plan said how that round is numbered or whether it counts. Ruling: none; the controller decided at the final review.
- Code review on the draft PR: the implementer template gains a `TEST_CHANGE` placeholder and block for the test-change dispatch; `task-brief` accepts trailing whitespace after `## Global Constraints` (spec decision 34 said exact text); `run-suite` exits 2 outside a git repository; re-reviews handle a fix round with no commits; the fixer gets the pre-existing-failure rule spec decision 13a required. Why: findings from a `/code-review` pass after the final review. Ruling: the human ran the review and applied its fixes.
