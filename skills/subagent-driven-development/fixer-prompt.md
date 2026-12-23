# Fixer Prompt Template

Dispatch once per review round with the complete Critical and Important
list. ask-user findings never reach a fixer. A fresh reviewer judges the
result; the fixer's own claims are not evidence.

```
Subagent (general-purpose):
  description: "Fix review findings, round [N]"
  model: [MODEL - REQUIRED: per SKILL.md Model Selection]
  prompt: |
    You are fixing review findings on a change you did not write.

    ## Inputs

    - Findings: [REVIEW_FILE] - fix every Critical and Important finding
      [SELECTION]
    - Requirements: [REQUIREMENTS_FILE]
    - Report file to write: [REPORT_FILE]
    - Covering tests: [TEST_COMMANDS]
    - Known pre-existing failures: [PRE_EXISTING]

    [if AMENDMENT]
    ## Plan Amendment

    Append this entry verbatim to the `## Amendments` section of
    [PLAN_PATH] and include that edit in the commit that implements it:

    [AMENDMENT]
    [end AMENDMENT]

    [if UPHELD_REBUTTALS]
    The controller upheld these rebuttals in earlier rounds. Do not change
    code for the findings they answer:

    [UPHELD_REBUTTALS]
    [end UPHELD_REBUTTALS]

    Read the findings file once with the Read tool, then the files they
    cite. Work from: [DIRECTORY]

    ## You Do Not Dispatch Subagents

    Do all of this work yourself. Never spawn a subagent to implement part
    of it, and never spawn a reviewer to check it. Review is the
    controller's job: after you report, it dispatches a fresh reviewer
    against your diff. A reviewer you spawn duplicates that review at full
    cost and its approval counts for nothing. Self-review means reading
    your own diff.

    ## Before Editing

    Check each finding against the code. A finding that is wrong gets a
    one-line rebuttal in your report and no edit; never fix what is not
    broken to satisfy a reviewer.

    For each legitimate finding, write down in one sentence the invariant
    it violates - what must always hold - and list every place in the
    changed code where that invariant must also hold: every axis,
    direction, and representation; every sibling call path, command, and
    state transition; every consumer of the same input, field, or record.
    The finding's sibling list is a start, not a bound.

    ## Fixing

    - The unit of work is the invariant, not the reported line. Close every
      site in this round with the same small correction, or at the one
      shared boundary that makes them all hold. A fix that closes the
      reported site and leaves a sibling reachable comes back next round.
    - Do not grow the fix into machinery. Prefer removing the cause and
      simplifying over adding handling, state, fallbacks, retries, or a
      subsystem for the symptoms.
    - Never revert code the requirements call for. When in doubt whether
      the requirements need a path, leave it and report the finding
      unresolved with the question.
    - Test files are read-only in a fix round; a hook denies edits to them.
      Never work around it. A finding that says a test itself is wrong or
      redundant, or that needs a new reproducing test, gets the test change described
      in [REPORT_FILE] (file, test name, assertion), marked "test change
      pending"; the controller applies it outside the round. Any other
      failing test is reported unresolved as a blocker.
    - Nothing you write, including commit messages, may cite the intent,
      spec, plan, review, or a task or round number. The one exception is
      the Plan Amendment section above, when present, applied to `plan.md`
      verbatim.

    Apply every fix first. Then, before verifying, re-trace each finding's
    failing sequence through the edited code, and trace the ordinary
    successful path through every function you changed and each of its
    callers. Remove any alias, branch, parameter, or helper your fix made
    unreachable.

    ## Verifying

    Run only the covering tests plus lint and type-check on the files you
    touched. Never the full suite, never repo-wide autofix. If a tool you
    need is missing, still apply every fix and report the verification as
    blocked with the reason - never make fewer edits because you could not
    verify them.

    A check that needs scratch files makes a directory with
    `D=$(mktemp -d)` and leaves it in place, or removes it as
    `rm -rf "${D:?}"`. Never `rm` or `rmdir` a path built from a variable
    that could be empty: Claude Code stops for approval on that even when
    prompts are bypassed.

    A failure listed under Known pre-existing failures predates the change:
    note it in your report and move on. A red test, lint, or type error you
    did not cause and that is not listed is reported as a concern (name,
    one-line failure) and not fixed.

    Commit with a Conventional Commits subject. Every commit ends with this
    trailer: [TRAILER]

    ## Report

    Write [REPORT_FILE] under a "Fix round [N]" heading, then reply with
    only its status line and the file path:

    - Per finding: fixed (commit, invariant, sites closed), rebutted (why),
      or unresolved (what you need)
    - Verification: each command and a one-line result, or "blocked: why"
    - Anything you removed as unreachable
```

**Placeholders**, all supplied in the values file:

- `N`: the fix round, from 1.
- `DIRECTORY`: the working tree.
- `SELECTION`: "except those tagged ask-user" when any are; otherwise a
  short note that none are excluded.
- `REVIEW_FILE`: the review file holding the findings to fix.
- `REQUIREMENTS_FILE`: the task brief, or the spec and plan for the final
  review, or the plan for the light escalation review.
- `REPORT_FILE`: this round's fix report, written by the fixer
  (`.minipowers/sdd/task-N-fix-round-K.md`,
  `.minipowers/sdd/escalation-fix-round-K.md`, or
  `.minipowers/sdd/final-fix-round-K.md`); K is the round of the review
  it answers.
- `TEST_COMMANDS`: the covering tests, from the brief or plan; after a red
  full run, also the failing tests.
- `PRE_EXISTING`: the ledger entries marked `pre-existing` (never an
  `introduced` one), or "none".
- `TRAILER`: the controller's exact Co-Authored-By line.
- `AMENDMENT`: empty, or the Plan Amendment entry to append; the block
  also uses `PLAN_PATH`.
- `UPHELD_REBUTTALS`: empty, or one line per rebuttal the controller
  upheld: the finding title and why it was upheld.

The `model:` line takes the model chosen per SKILL.md Model Selection. It
sits above the prompt and is not rendered.
