**Supersedes:** none

# Token cuts in subagent-driven-development

Cut the tokens subagent-driven-development (SDD) spends on prompts and
working files, and the number of full-suite runs per cycle, without
removing any check a reviewer relies on.

## Open questions from intent

- **A red scoped test the subagent did not write.** Answered: the
  implementer or fixer reports it as a concern (test name, one-line
  failure) and does not fix it. Before dispatching the review, the
  controller runs only that test at BASE in place and
  records the result in the ledger as `pre-existing` or `introduced`.
  Rejected: the subagent checks BASE itself, because every subagent would
  then need worktree handling and the same check would repeat across
  dispatches.
- **Does the render script hold the rules?** Answered: no. Templates stay
  the single source of every rule; `render-prompt` only fills them.
  Rejected: rules inside the script, because bash strings are harder to
  read and review than Markdown and would split each rule across two
  places.

## Areas of concern

Consulted: no policy skills exist in this repository or its plugin. None.

## Decisions

### Full-suite runs and kickoff

1. **Kickoff runs a toolchain check, not a baseline.** It runs one test
   file plus lint and type-check scoped to the existing files in the
   plan's Files that change list, where the tool takes paths; whole-repo
   only where it cannot. The test file is the first existing test file in
   that list; if every listed test file is new, the existing test file
   closest in the tree to the first listed source file; if the repository
   has no tests, the check is skipped. Results, or the skip, go to the
   ledger under a `Toolchain` heading. Reason: on a
   large repository a full suite, and whole-repo lint or type-check, takes
   minutes, and kickoff only needs to prove the toolchain resolves.
   Rejected: one test file plus whole-repo lint and type-check, because it
   keeps two full-repo passes for a record the final run supplies anyway.
2. **Pre-existing failures are checked one at a time at BASE.** Any red
   test, lint, or type error a subagent did not cause (decision in Open
   questions) and every failure in the final full run is checked by the
   controller with only that test or that file's lint or type-check, in
   place: with a clean tree (`git status --porcelain` empty), `git switch
   --detach BASE`, run the check, and return with `git switch -`. A
   failure is `pre-existing` only when the same test fails the same way at
   BASE; anything else is `introduced`. When `git diff --name-only BASE..HEAD`
   touches a dependency manifest, lockfile, or build config, the BASE run
   is skipped and each failure is `introduced`, because the switch keeps
   the branch's installed dependencies. Results go to the ledger under a
   `Pre-existing` heading; the final reviewer's `[PRE_EXISTING]` value is
   that list's `pre-existing` entries, or `none`.
3. **The full suite runs at most twice per cycle.** Final Review step 3
   runs it once before the first final review. Step 7 runs it once after
   the fix loop converges, and only if fix rounds changed code. Fix
   rounds never run it. A failure in the step 7 run that the BASE check
   marks `introduced` becomes a finding for one more fix round, whose
   fixer reruns only the failing tests and the covering tests; the full
   suite does not run again. The PR body's Validation then states that
   the last full run preceded the final fix and names the tests rerun
   since. Reason: on a large repository each full run costs minutes, and
   scoped reruns cover the code a fix touched.
4. **Re-reviewers know the suite output predates the fixes.** The final
   re-review prompt states the commit the suite output was taken at and
   tells the reviewer to judge fix commits by the fixer's scoped
   verification. A fix with no scoped evidence for the code it changed is
   a finding.

### Suite output

5. **`run-suite` runs and records the full suite.** New script
   `scripts/run-suite RAW_OUT CMD [CMD...]`. It runs each CMD with
   `bash -c`, truncates RAW_OUT at start, and for each command appends a
   `### $ <CMD>` line, the command's
   combined stdout and stderr, and a `### exit <code>` line, then writes
   the summary next to it: RAW_OUT with a trailing `.txt` replaced by
   `-summary.md`, or with `-summary.md` appended when it has no `.txt`.
   Commands run from the repository root, in order, and a failing
   command does not stop the later ones. It exits 0 when every command exited 0, 1 when
   any failed, 2 on a usage error. This replaces the `suite-summary RAW
   OUT` design: the script records exit codes itself, so no summary
   depends on the controller's paraphrase of a run.
6. **The summary is mechanical.** RAW_OUT `full-suite-<head7>.txt`
   produces `full-suite-<head7>-summary.md` holding, in order: one line
   per command with its exit code; the raw file's line count; per class
   (`warning`, `deprecat`, `error`, `fail`, `skip`, matched
   case-insensitively as substrings) the hit count and the first 50 hit
   line numbers in RAW_OUT; the last 20 lines of RAW_OUT. Reasons: the
   final reviewer must flag failures and noise, and runners print those
   words; 50 line numbers per class bounds the summary on a noisy suite
   while the count still shows its scale; test runners (pytest, jest, go
   test, cargo test) print their totals in their final lines, and 20
   lines covers a totals block plus one lint summary.
7. **The final reviewer reads the summary first.** It gets the summary
   path and the raw path, and is told to open RAW_OUT at every flagged
   line before reporting suite noise or failures. The skill also says to
   run each suite command in its runner's quiet mode where it has one.

### Prompt rendering

8. **`render-prompt` fills templates; templates hold the rules.** New
   script `scripts/render-prompt TEMPLATE VALUES OUT`. It takes the
   template's first fenced block, keeps the lines after its `prompt: |`
   line, removes their common four-space indent, and writes the result to
   OUT with placeholders filled. It prints `wrote <OUT>: <lines> lines`.
   Each dispatch becomes: "Read `<OUT>` in full with the Read tool, then
   follow it." The controller still sets the Agent call's description and
   model itself, per Model Selection. Reason: the filled template stays
   in the controller's context for the rest of the session, about 1.0k
   to 2.3k tokens per dispatch (6,267 to 9,199 bytes per prompt block),
   and rendering moves it into a file the controller never reads.
9. **Values file format.** Sections start at a line `=== NAME ===` and
   run to the next such line or end of file; NAME is `[A-Z][A-Z0-9_]*`.
   A section's value is its lines with leading and trailing blank lines
   removed. `=== ` was chosen over `## ` because values (amendment
   entries, context) can contain Markdown headings.
10. **Placeholders.** A placeholder is `[NAME]` with NAME as above.
    `render-prompt` substitutes values literally, with no regex or `sed`
    replacement escapes, so a value may contain `&`, `\`, `/`, or `[X]`.
    It exits 3 naming every placeholder the template uses that VALUES
    does not define, and every VALUES section the template does not use.
    An empty section substitutes as empty. Checking happens against the
    template before substitution, so placeholder-like text inside a
    value never triggers a failure.
11. **Tier lines.** A prompt line starting `[heavy] ` or `[light] ` is
    kept, prefix removed, only when the `TIER` value matches; the other
    is dropped. A template with tier lines requires a `TIER` value of
    `heavy` or `light`, else exit 3. The implementer template's
    Tier-Specific Values table becomes paired tier lines in the prompt.
12. **Conditional blocks.** Lines `[if NAME]` and `[end NAME]` bracket a
    block that is kept, marker lines removed, when NAME's value is
    non-empty, and dropped when it is empty. The Fix Round, Plan
    Amendment, and Upheld Rebuttals blocks use this. A NAME used only in
    `[if NAME]` still counts as used.
13. **Rendered files live in the workspace.** OUT is
    `.minipowers/sdd/prompt-<role>-<key>.md`. Role is `implementer`,
    `task-reviewer`, `fixer`, or `final-reviewer`. Key is `task-N` (first
    implementer or review of a task), `task-N-round-K` (fix round K and
    its re-review), `final-round-K`, `escalation-round-K`, or `plan` (the
    light-tier implementer). VALUES is the same path with `-values`
    before `.md`. The builder check in brainstorming stays inline: it
    runs once per change.
13a. **Implementer and fixer pre-existing input.** The templates'
    Baseline section becomes Known pre-existing failures: the ledger's
    entries marked `pre-existing` so far, or `none`, plus the rule from Open
    questions (report a red test you did not cause as a concern; do not
    fix it).

### Re-reviews

14. **Re-reviews read the fix range first.** A task or final re-review's
    primary inputs, read in this order, are the previous round's review
    file, this round's fix report, and `review-package PREV_HEAD HEAD`.
    Consult-on-demand paths, opened only to check a named point: a fresh
    `review-package BASE HEAD`, the spec and plan (final) or brief
    (task), the implementer's original report, and the suite summary
    (final). Reason: a re-review otherwise re-reads the whole range at
    `-U10` every round. Rejected: the fix range alone, because a sibling
    site a fix left open is by definition absent from the fix diff, and
    judging "grew past what its finding required" needs the requirements.
15. **Sibling sites are checked in the full package.** The re-reviewer
    greps the BASE..HEAD package for every prior finding's Also-at sites
    and reads each fix-touched file in full there.
16. **Coverage for later final rounds.** In round 2 onward, the final
    reviewer's Reviewed list must name every file the fix range touched
    and every file in a prior finding's Also-at list. A missing one is
    re-dispatched as today. Round 1 keeps the every-changed-file rule.
17. **One name scheme per review series, K from 1.**
    - Task reviews: `task-N-review-round-K.md`.
    - Final reviews: `final-review-round-K.md`.
    - Fix reports: `task-N-fix-round-K.md`, `final-fix-round-K.md`.
    - Light-tier escalation review: `escalation-review-round-K.md`.

    Each re-review gets the previous round's file as `[REVIEW_FILE_PREV]`
    and writes its own. This replaces `task-N-review.md`,
    `review-findings-BASE..HEAD.md`, `fix-report-round-N.md`, and the
    shared `[FINDINGS_FILE]` that meant both input and output.
18. **Fixers write one report per round.** A fixer writes its round's fix
    report instead of appending to the implementer's report. A "test
    change pending" follow-up implementer appends to that same round
    file, because the re-review covers both commits. The implementer's
    report is written once.
19. **Upheld rebuttals carry forward.** Every rebuttal the controller
    upheld in an earlier round goes into later fixer and re-reviewer
    prompts as the `UPHELD_REBUTTALS` value, one line each (finding title,
    why upheld), so a later round does not re-raise it.

### Briefs

20. **Briefs carry the Global Constraints.** `task-brief` writes the
    plan's `## Global Constraints` section, from its heading to the next
    heading of the same or higher level or a `---` line, at the top of
    every brief, followed by the task. A plan without the section yields
    a brief without it, and no error. Reason: writing-plans says every
    task implicitly includes the Global Constraints, and today no brief
    carries them.
21. **A task ends at any heading of its level or higher.** The task's
    text runs from its `Task N` heading to the next heading whose level
    is the same or higher, whether or not it is a task, so the last task
    no longer swallows `## Amendments`.
22. **Fences are tracked by their opener.** A fence opens on a line
    starting with three or more backticks or tildes and closes only on a
    line of the same character, at least as long, with nothing after it
    but whitespace. Headings inside fences are ignored, as today.
23. **The task reviewer's constraints slot narrows.** `[GLOBAL_CONSTRAINTS]`
    becomes `[EXTRA_CONSTRAINTS]`: constraints that bind the task and are
    not in the brief (spec-sourced, or on light escalation where the plan
    is the brief), or `none`.

### Reviewer output

24. **No Strengths section.** Both reviewer templates drop it; no reader
    consumes it.
25. **The final reviewer's reply is short.** Its findings already go to
    the findings file as it works. Its final message is only its Declined
    to judge section, its Assessment, and the findings file path. The
    findings file holds the full Output Format.
26. **Read-order lines follow the input lists.** The task reviewer's
    "read the three files" line and the final reviewer's read line name
    the primary inputs for a first review and for a re-review.

### Tests

27. **A small test harness for the scripts.** New `tests/run` runs every
    `tests/scripts/test-*.sh` and exits non-zero if any fails. Each test
    file is plain bash with no framework: it builds fixtures from
    `tests/scripts/fixtures/` in a `mktemp -d` git repository, runs the
    script, and compares output with expected literals. Covered:
    `render-prompt`, `run-suite`, `task-brief`. `review-package` and
    `sdd-workspace` do not change and get no tests. Reason: the three
    scripts hold all new logic in this change, and a plain bash harness
    adds no dependency to a repository that has none.

### Docs and version

28. **PR template.** The Review line says later rounds cover the fix
    range plus the prior findings' sibling sites, replacing "on the files
    the fixes touched". Validation's Test line
    gains: when the last full run preceded the final fix, say so and name
    the tests rerun since.
29. **Version.** `plugin.json` and `marketplace.json` go from 0.5.0 to
    0.6.0: new scripts and changed working-file names are a feature
    change.

### Settled during the builder check (my calls)

30. **Template shape.** All four templates already open with one fenced
    block holding `prompt: |`; the builder keeps that shape. The
    `Subagent`, `description`, and `model` header lines above `prompt: |`
    stay as controller documentation and are not rendered. Each
    template's placeholder notes stay outside the block, rewritten to the
    new names. Every bracketed prose slot in a prompt becomes a named
    placeholder: the implementer's context slot is `[CONTEXT]`, its
    baseline slot `[PRE_EXISTING]`. `[FINDINGS_FILE]` and
    `[FIX_ROUND_BLOCK]` are removed everywhere: the input is
    `[REVIEW_FILE_PREV]`, the output `[REVIEW_FILE]`, and the Fix Round
    text sits inline in an `[if REVIEW_FILE_PREV]` block.
    `[GLOBAL_CONSTRAINTS]` becomes `[EXTRA_CONSTRAINTS]`.
31. **Round 1.** `REVIEW_FILE_PREV` is empty on a first review, which
    drops the Fix Round block and selects the first-review read line.
    The fixer template does not know its series; it gets its report path
    as `[REPORT_FILE]`. Escalation fix reports are
    `escalation-fix-round-K.md`.
32. **BASE checks and the toolchain check are controller prose.** The
    controller picks each command from the plan's Proof and `Run:` lines
    and the project's documented commands. No script does it, so decision
    27's script list stands.
33. **A red step 3 run.** `run-suite` exiting 1 is normal input, not a
    stop. The controller BASE-checks each failure; `pre-existing` ones go
    to `[PRE_EXISTING]`, and `introduced` ones are listed to the first final
    reviewer, which must file each as a finding. Fixing waits for the
    review, so one fix round covers suite failures and review findings.
34. **`task-brief` edge cases.**
    - The constraints heading matches exactly `## Global Constraints`,
      case-sensitive, the first one outside a fence.
    - A `---` line outside a fence ends a task as well as the
      constraints section.
    - The trailing Reminders block stays, after the task text.
35. **Workspace cleanup is unchanged.** The workspace's `*` gitignore
    already covers every new file, and `sdd-workspace --reset` already
    wipes them.
36. **Shell target and value handling.** The scripts run on bash 3.2,
    the macOS default, with no bash 4 features. `render-prompt` reads
    values from the file and never passes them through `awk -v`, which
    would interpret backslash escapes. The repository has no CI, so
    `tests/run` is run by hand and named in the plan's Proof.

## Limitations

- **A fix-induced defect in a file the fix did not touch and no finding
  listed can be missed by a re-review.** Cost: one escape class the full
  range would catch. Acceptable: the existing rule to name a concrete
  risk and check its call sites covers the likely paths, and the final
  round-1 review still covers every changed file.
- **Implementers no longer see a list of pre-existing failures.** Cost: a
  red unrelated test costs one concern and one scoped BASE run by the
  controller. Acceptable: it replaces a full-suite run at kickoff.
- **Kickoff's scoped lint and type-check can miss toolchain problems in
  other areas.** Cost: they surface at Final Review step 3 instead.
  Acceptable: implementers only touch the plan's files.
- **The summary's keyword match is heuristic.** Cost: noise using none of
  the five words is not flagged. Acceptable: the reviewer has the raw
  path and the tail, and the counts are exact for what they match.
- **After a red step 7 run, no full run covers the final fix.** Cost: a
  regression outside the covering tests could merge unnoticed by this
  gate. Acceptable: the PR states it, and CI is the human's gate.
- **Markdown rule changes are not tested.** Cost: a wrong rule is caught
  only in use. Acceptable: as today; the scripts carry the logic.
- **The builder check prompt stays inline.** Cost: one dispatch's prompt
  in the controller's context per change. Acceptable: it runs once and
  is about 40 lines.

## Living docs impact

- **`ARCHITECTURE.md`:**
  - Codemap, `skills/subagent-driven-development`: the scripts list adds
    `render-prompt` (fills a template's prompt block into a workspace
    file) and `run-suite` (runs the full suite and writes a mechanical
    summary). New invariant: templates are the only source of subagent
    rules; `render-prompt` holds none.
  - New codemap entry `tests`: plain bash tests for the SDD scripts, run
    by `tests/run`.
  - Cross-cutting, Artifacts: subagents receive their prompts as files,
    too.
  - Cross-cutting, Test runs: the controller runs the full suite at most
    twice per cycle; pre-existing failures are checked one at a time at
    BASE.
- **`README.md`:** a Development section documents `bash tests/run`.
- **`skills/writing-plans/SKILL.md`, Test Commands:** "the controller runs
  it once before the final review" becomes "the controller runs it at
  most twice, around the final review".
