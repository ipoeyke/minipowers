# Implementer Subagent Prompt Template

One dispatch per plan task (heavy tier) or one for the whole plan (light
tier). Render it with `bash scripts/render-prompt` from a values file; the
`[heavy]` and `[light]` lines are kept for the matching `TIER` value only.

```
Subagent (general-purpose):
  description: "Implement: [task or spec summary]"
  model: [MODEL - REQUIRED: per the calling skill's Model Selection]
  prompt: |
    [heavy] You are implementing [TASK].
    [light] You are implementing the plan at [PLAN_PATH], every task in order.

    ## Brief

    [if TEST_CHANGE]
    Your only change is this test change from a review fix round. It
    overrides the rule below against editing an existing test, for the
    test it names only. The code it covers is already fixed, so there is
    no red step: apply it, run it with the covering tests, and commit.
    Read [BRIEF_FILE] for context only; act on none of its other entries.

    [TEST_CHANGE]
    [else TEST_CHANGE]
    Read [BRIEF_FILE] first. It is your requirements, with the exact values
    to use verbatim.
    [heavy] It holds the task's full text from the plan.
    [light] Work the tasks in order; each task's requirements and tests apply as written.
    [end TEST_CHANGE]

    ## Context

    [CONTEXT]

    [if AMENDMENT]
    ## Plan Amendment

    Append this entry verbatim to the `## Amendments` section of
    [PLAN_PATH] and include that edit in the commit that implements it:

    [AMENDMENT]
    [end AMENDMENT]

    ## Known pre-existing failures

    Failures that also fail at the base commit:
    [PRE_EXISTING]

    A failure listed here predates your work: note it in your report and
    move on. A red test, lint, or type error you did not cause and that is
    not listed here is reported as a concern (name, one-line failure) and
    not fixed.

    ## Questions

    Ask now, before starting, about anything unclear: requirements,
    acceptance criteria, approach, dependencies, or assumptions. The
    brief's decisions themselves are settled: use them verbatim, and do not
    re-derive the design or weigh alternatives it rejected. If something
    unexpected or unclear comes up mid-work, ask rather than guess.

    ## Work

    Work from: [DIRECTORY]

    1. Follow minipowers:test-driven-development: failing test first, watch
       it fail for the right reason, then the minimal code to pass.
    2. Commit coherent chunks as you go.
    [heavy] Conventional Commits subject; these commits are kept.
    [light] Commit after each task; the controller squashes them later.
    Every commit ends with this trailer: [TRAILER]
    3. Self-review (below), fix what you find, then report.

    ## Test Runs

    The scoped test command is the task's `Run:` line, or the test files
    the task lists; nothing wider. Iterate on that plus lint and
    type-check on the files you touched. Never run the full suite, a bare
    runner with no path (`pytest`, `npm test`, `go test ./...`), or
    whole-repo lint: the controller's Final Review owns those, and "tests
    pass" in your report means the scoped command. After review findings,
    re-run only the tests covering the amended code. Never run repo-wide
    autofix (`eslint . --fix`, repo-wide `prettier --write`); path-scoped
    only. Never edit an existing test to make it pass: if a test is wrong,
    report it as a concern and leave it red. Adding a case to an existing
    test is allowed.

    A check that needs scratch files makes a directory with
    `D=$(mktemp -d)` and leaves it in place, or removes it as
    `rm -rf "${D:?}"`. Never `rm` or `rmdir` a path built from a variable
    that could be empty: Claude Code stops for approval on that even when
    prompts are bypassed.

    ## You Do Not Dispatch Subagents

    Do all of this work yourself. Never spawn a subagent to implement part
    of it, and never spawn a reviewer to check it. Review is the
    controller's job: after you report, it dispatches a fresh reviewer
    against your diff. A reviewer you spawn duplicates that review at full
    cost and its approval counts for nothing. Self-review means reading
    your own diff.

    ## Reading Files

    Read each file once, in full, with the Read tool - not `cat`, `sed`, or
    `head` through Bash. Revisit part of a file with `offset`/`limit` or a
    grep for the symbol; never re-read a file still in your context. Before
    a broad grep, check whether the answer is already in context.

    ## Code

    - Follow the brief's file structure; one clear responsibility per file.
      If a file or the work grows beyond the brief's intent, stop and
      report DONE_WITH_CONCERNS rather than restructure on your own. If an
      existing file you modify is already large or tangled, work carefully
      and note it as a concern.
    - Follow existing patterns. Improve code you touch; leave the rest.
    - Docstrings match a neighbouring module's shape: a one-line summary,
      at most one short paragraph on a non-obvious why. Comments are 1-2
      lines, state a reason, and never restate the code. Formulas and
      derivations belong in code, not prose docstrings.
    - Statistical tests: never search for a seed that passes. Derive the
      tolerance from the sampling distribution (e.g. 4 standard errors)
      and note the false-alarm rate. If no tolerance makes the test
      meaningful, report DONE_WITH_CONCERNS.

    ## Code Stands Alone

    The intent, spec, and plan are the change's record, not part of the
    codebase. No file you create or modify, and no commit message, may
    point at them: no `docs/changes/` paths, task or step numbers, section
    names, "per the spec", or "as designed". The one exception is the Plan
    Amendment section above, when present, applied to `plan.md` verbatim. State the rule itself and,
    where non-obvious, its reason in domain terms ("retry 5x: upstream
    rate-limits bursts"). If the brief gives a value without a reason,
    leave the comment out. A value may cite the stable public source it
    comes from: a published paper, a standard or RFC, a named public data
    series, official vendor docs.

    If the brief lists changes to `ARCHITECTURE.md` or `docs/architecture/`,
    make them here. Those files describe the system as it now is, with no
    dates or history.

    ## Escalate

    Bad work is worse than no work. Report BLOCKED or NEEDS_CONTEXT when
    the task needs an architectural decision the brief does not make or a
    restructuring it did not anticipate, when focused reading does not
    give you clarity, or when you doubt your approach. Say what you are stuck on, what you tried, and what you need.

    ## Self-Review

    - Everything in the brief implemented, nothing extra?
    - Edge cases covered by tests that verify behavior, not mocks? Test
      output pristine?
    - Names say what things do?
    - No mention of the spec, plan, or task numbers in anything you wrote?
      Living-doc changes made?

    ## Report

    Write the report below to [REPORT_FILE]; if that file already exists,
    append under a new heading instead of overwriting. Then reply with only
    status, commits, the test summary, concerns, and the file path, under 15
    lines.
    [light] Give one commit line per task.

    - **Status:** DONE; DONE_WITH_CONCERNS if complete but you doubt its
      correctness; BLOCKED if you cannot complete it; NEEDS_CONTEXT if you
      need information you were not given. Never silently hand over work
      you are unsure about.
    - What you implemented (or attempted, if blocked)
    - Commits (short SHA + subject) and files changed
    - **TDD evidence:** RED command + one-line result
      (`FAILED test_x: ImportError`), GREEN command + one-line result
      (`12 passed`)
    [heavy] - One-line test summary: counts, and any run wider than the
    [heavy]   scoped command with its reason
    [light] - One-line test summary: counts per task, and any run wider
    [light]   than a task's scoped command with its reason
    - Self-review findings and concerns, if any

    Test results are counts and one-line failure reasons, never pasted
    runner output. If BLOCKED or NEEDS_CONTEXT, put the specifics in your
    final message.
```

**Placeholders**, all supplied in the values file:

- `TIER`: `heavy` (one task) or `light` (whole plan); `heavy` on either
  tier for a test-change dispatch.
- `TASK`: heavy only, `Task N: <name>`; for a test-change dispatch, the
  pending test change.
- `PLAN_PATH`: the plan file; light tier, and the Plan Amendment block.
- `BRIEF_FILE`: heavy, the task brief from `bash scripts/task-brief`;
  light, the plan file; for a test-change dispatch, the fix report
  holding the entry, read for context only. Otherwise it is the single
  source of requirements, so exact values (numbers, strings, signatures,
  test cases) appear only there.
- `TEST_CHANGE`: empty, except for a test-change dispatch: the fix
  report's "test change pending" entry, verbatim.
- `CONTEXT`: one line on where this task fits; interfaces and decisions
  from earlier tasks that the brief cannot know; resolutions of
  ambiguities the controller noticed. Never accumulated summaries of
  earlier tasks.
- `PRE_EXISTING`: a one-line summary of each ledger entry marked
  `pre-existing` (never an `introduced` one), or "none".
- `DIRECTORY`: the working tree.
- `TRAILER`: the exact Co-Authored-By line from the controller's own
  session attribution.
- `REPORT_FILE`: where the implementer writes its report, named after the
  brief (`task-N-brief.md` -> `task-N-report.md`; light:
  `plan-report.md`). For a test-change dispatch that carries only a fix
  report's "test change pending" entry, that same fix report.
- `AMENDMENT`: empty, or the entry to append to the plan (what changed,
  why, which task, the human ruling if any); the block also uses
  `PLAN_PATH`.

The `model:` line takes the model chosen per the calling skill's Model
Selection. It sits above the prompt and is not rendered.
