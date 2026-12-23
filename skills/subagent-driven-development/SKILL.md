---
name: subagent-driven-development
description: Use when executing implementation plans with independent tasks in the current session
---

# Subagent-Driven Development

Execute a committed plan with fresh implementer subagents, adversarial
review, and a fix loop whose reviewer never judges its own prescription.
The change ends as a draft pull request; marking it ready and approving
it belong to the human.

The plan's **Tier** header picks the mode:

- **Heavy:** one implementer per task, a task review after each, a commit
  per task, then one whole-branch review.
- **Light:** one implementer for the whole plan, no task reviews, one
  whole-branch review, then everything squashes into a single commit.

Subagents never inherit your session's context: you construct exactly what
each one needs. That keeps them focused and preserves your context for
coordination.

**Continuous execution:** do not pause between tasks to check in. Stop only
for a BLOCKED status you cannot resolve, ambiguity that prevents progress,
a finding tagged ask-user, or completion.

## The Process

```dot
digraph process {
    rankdir=TB;

    subgraph cluster_per_task {
        label="Per Task (heavy) / once for the plan (light)";
        "Dispatch implementer (./implementer-prompt.md)" [shape=box];
        "Implementer asks questions?" [shape=diamond];
        "Answer questions, provide context" [shape=box];
        "Implementer implements, tests, commits, self-reviews" [shape=box];
        "Heavy: review-package, dispatch task reviewer (./task-reviewer-prompt.md)" [shape=box];
        "Spec ✅ and quality approved?" [shape=diamond];
        "Dispatch fixer (./fixer-prompt.md) for Critical/Important" [shape=box];
        "Mark task complete in todos and ledger" [shape=box];
    }

    "Kickoff: reset workspace, toolchain check" [shape=box];
    "Read plan, note global constraints, create todos" [shape=box];
    "Pre-flight plan review" [shape=box];
    "More tasks remain?" [shape=diamond];
    "Final review loop (./code-reviewer.md, ./fixer-prompt.md)" [shape=box];
    "Light: squash to one commit" [shape=box];
    "Push branch, open draft PR" [shape=box style=filled fillcolor=lightgreen];

    "Kickoff: reset workspace, toolchain check" -> "Read plan, note global constraints, create todos";
    "Read plan, note global constraints, create todos" -> "Pre-flight plan review";
    "Pre-flight plan review" -> "Dispatch implementer (./implementer-prompt.md)";
    "Dispatch implementer (./implementer-prompt.md)" -> "Implementer asks questions?";
    "Implementer asks questions?" -> "Answer questions, provide context" [label="yes"];
    "Answer questions, provide context" -> "Dispatch implementer (./implementer-prompt.md)";
    "Implementer asks questions?" -> "Implementer implements, tests, commits, self-reviews" [label="no"];
    "Implementer implements, tests, commits, self-reviews" -> "Heavy: review-package, dispatch task reviewer (./task-reviewer-prompt.md)";
    "Heavy: review-package, dispatch task reviewer (./task-reviewer-prompt.md)" -> "Spec ✅ and quality approved?";
    "Spec ✅ and quality approved?" -> "Dispatch fixer (./fixer-prompt.md) for Critical/Important" [label="no"];
    "Dispatch fixer (./fixer-prompt.md) for Critical/Important" -> "Heavy: review-package, dispatch task reviewer (./task-reviewer-prompt.md)" [label="re-review"];
    "Spec ✅ and quality approved?" -> "Mark task complete in todos and ledger" [label="yes"];
    "Mark task complete in todos and ledger" -> "More tasks remain?";
    "More tasks remain?" -> "Dispatch implementer (./implementer-prompt.md)" [label="yes (heavy)"];
    "More tasks remain?" -> "Final review loop (./code-reviewer.md, ./fixer-prompt.md)" [label="no"];
    "Final review loop (./code-reviewer.md, ./fixer-prompt.md)" -> "Light: squash to one commit";
    "Light: squash to one commit" -> "Push branch, open draft PR";
}
```

## Project Commands

Every project command you run or write down - the toolchain check, BASE
checks, the full-suite run, values files, the ledger, your own task
notes - is copied verbatim from where the project defines it: the plan's
Proof and `Run:` lines, the Makefile, CI config, or package scripts.
Never rebuild a command from a description such as "make test runs ruff,
mypy, and pytest", and never shorten it or add flags. Where a step runs a
command on specific files, append those paths and change nothing else.

A make target is resolved to the commands its recipe runs: read the
recipe, expand it with `make -n <target>`, and use each command exactly
as printed. In the full-suite run each becomes its own `run-suite`
argument, so one failure does not stop the rest and each command gets
its own exit code and excerpt. Pass the target itself only when its
recipe cannot run line by line: it carries shell state from one line to
the next, or calls `$(MAKE)`.

## Kickoff

Execution starts when `docs/changes/<id>/plan.md` is committed. The
intent, spec, and plan are already on the branch; this skill adds code.

1. Check for a ledger (see Durable Progress). If one lists completed work,
   this is a resume: skip steps 2-4 and continue where it stops.
2. Require a clean tree (`git status --porcelain` empty) on the change's
   feature branch; otherwise stop and ask. Never execute on main/master.
3. Clear earlier runs' artifacts: `bash scripts/sdd-workspace --reset`. Stale
   briefs, diffs, and reports otherwise surface in reviewers' greps.
4. Record the base SHA (`git rev-parse HEAD`, the plan commit) and run a
   **toolchain check**: one test file, plus lint and type-check scoped to
   the existing files in the plan's Files that change list (whole-repo
   only where the tool takes no paths). The test file is the first
   existing test file in that list, else the existing test file closest
   in the tree to the first listed source file; with no tests, skip.
   Commands follow Project Commands. Record the result or the skip under
   `Toolchain` in the ledger. It proves the toolchain resolves; failures
   that predate the change are found one at a time as they surface (see
   Pre-existing Failures).

## Pre-Flight Plan Review

Before Task 1, scan the plan once for tasks that contradict each other or
the Global Constraints, and for anything the plan mandates that the review
rubric treats as a defect (a test that asserts nothing, a duplicated logic
block). Resolve a finding yourself when the spec settles it or the fix does
not change what gets built (task order, duplicated tests, mismatched
names): edit the task text in place (briefs omit Amendments), add an
Amendments entry, commit `docs: amend plan - <what>`, and continue. Batch
only the rest into one question with a recommendation per item. If the scan
is clean, proceed without comment.

## Model Selection

- **Implementers and fixers: Sonnet** (mid tier). A well-specified plan
  makes implementation mechanical enough for it, and cheaper models take
  2-3x the turns.
- **Task reviewers and re-reviewers: Opus** (strong tier).
- **Final whole-branch reviewer and its re-reviews: the strongest available
  model** - Fable if the Agent tool offers it, else Opus. It is the one
  dispatch that sees the whole branch.

Only sanctioned deviation: a Sonnet implementer BLOCKED on reasoning depth
is re-dispatched on Opus. Always set the model explicitly - an omitted
model inherits your session's, often the most expensive. If the lineup
changes, map by tier.

## Dispatching

Every role is dispatched the same way:

1. Get the workspace path from `bash scripts/sdd-workspace` once per run,
   and reuse the absolute path it prints.
2. Write the values file `<workspace>/prompt-<role>-<key>-values.md` with
   the Write tool, one `=== NAME ===` header line per placeholder with its
   value below. Fill each role's values from the notes under its
   template's prompt block; the keys are listed below. Every name used in
   an `[if NAME]` must still be defined, empty when the block should drop.
3. Run `bash scripts/render-prompt <template> <values>
   <workspace>/prompt-<role>-<key>.md` as a command of its own, with
   absolute paths and no `cd`, `$(...)`, or chaining around it. Exit 3
   lists every name to fix.
4. Dispatch with description and model set per Model Selection and the
   prompt "Read `<path>` in full with the Read tool, then follow it."

Roles are `implementer`, `task-reviewer`, `fixer`, and `final-reviewer`
(template `code-reviewer.md`). Keys are `task-N` (heavy implementer),
`task-N-round-K` (a task review or fix round), `final-round-K`,
`escalation-round-K`, and `plan` (the light implementer); K is the
round in the matching file names. A test-change dispatch is role
`implementer` with its fix round's key.

Every value is defined once, in the notes under its prompt block, which
also say how it varies by round. This file names only where you get it:
`PRE_EXISTING` from the ledger's Pre-existing entries, `INTRODUCED` from
the BASE checks of the first full run, `CONTEXT` from what you know
across tasks, `EXTRA_CONSTRAINTS` from the spec's constraints that bind
the task and are not in the brief, `TRAILER` from your own
session attribution, `AMENDMENT` from Plan Amendments.

## Dispatching an Implementer

**Heavy:** run `bash scripts/task-brief PLAN_FILE N` (always through
`bash`: plugin packagers can strip exec bits); it writes the plan's Global
Constraints plus the task to a file and prints `wrote <path>: <n> lines`. **Light:** the plan file itself is the
brief - the implementer works every task in order, committing after each.

Fill [implementer-prompt.md](implementer-prompt.md) from its notes. The
brief is the file `bash scripts/task-brief` printed (light: the plan).
`TRAILER` must be your own session's line, or subagents substitute their
own model name.

## Handling Implementer Status

- **DONE:** heavy: check any failure the report names per Pre-existing
  Failures, run `bash scripts/review-package BASE HEAD` (BASE = the SHA
  you recorded before dispatching, never `HEAD~1`, which drops all but the
  last commit), and dispatch the task reviewer with the printed path as
  its diff file. Light: run the escalation check, then go to Final Review.
- **DONE_WITH_CONCERNS:** read the concerns. Check any failure they name
  per Pre-existing Failures. Resolve correctness or scope doubts before
  review; note observations and proceed.
- **NEEDS_CONTEXT:** provide it and re-dispatch.
- **BLOCKED:** add context and re-dispatch on the same model; or move to a
  stronger model if it needs more reasoning; or split the task if it is too
  large; or escalate to the human if the plan is wrong. Never retry
  unchanged.
- **No report (the subagent died):** inspect `git status`, `git diff`, and
  the report file. If the edits are complete and the covering tests pass,
  commit and proceed to review. Otherwise resume the same agent
  (SendMessage) with what is done, what remains, and which tests fail - a
  fresh dispatch collides with the half-finished work.

### Light Escalation

After the light implementer reports, run `git diff --name-only
<base>..HEAD | wc -l`. Switch to heavy when the count exceeds the plan's
File Structure by more than 3, or when a non-DONE status reports
ballooning scope or an interface ambiguity the plan did not anticipate.
Run one task review over the commits so far (its brief and report per
the task reviewer's notes), then dispatch any unfinished tasks one at a
time. Nothing is squashed.
Record the switch in the ledger and as a plan amendment.

## Pre-existing Failures

A red test, lint, or type error a subagent reports it did not cause, and
every failure in a full run, is checked by running only that test, or that
file's lint or type-check, in place at BASE: with a clean tree
(`git status --porcelain` empty), run `git switch --detach <BASE>`, run
the check, and return with `git switch -`. If the tree is not clean, or
either switch fails, stop and ask; before the next dispatch, `git
branch --show-current` names the feature branch and `git status
--porcelain` is empty. BASE is the SHA recorded at Kickoff, not a task's
start. When `git diff --name-only <BASE>..HEAD` touches a dependency
manifest, lockfile, or build config, skip the BASE run and record each
failure `introduced`: the switch keeps the branch's installed dependencies
and build outputs. Record each under `Pre-existing` in the
ledger before dispatching the review: `pre-existing` only when the same
test fails the same way at BASE, otherwise `introduced`. A fresh worktree
is not used: it lacks gitignored dependencies, and an editable install
still imports the main checkout's code.

## Task Review

Fill [task-reviewer-prompt.md](task-reviewer-prompt.md) from its notes.
The template carries the process rules.

- Do not ask the reviewer to re-run tests the implementer ran, and add no
  open-ended directives ("check all uses") without a task-specific reason.
- Never pre-judge: if your prompt contains "do not flag", "at most Minor",
  or "the plan chose", you are sparing yourself a review loop. Let the
  reviewer raise it and adjudicate afterwards.

## Handling Findings

Findings are claims, not verdicts. Verify each against the code before
acting, push back with technical reasoning when one is wrong, and never
respond performatively ("Great catch!"). If a finding is unclear, get it
clarified before fixing anything - findings are often related, and partial
understanding produces wrong fixes. Treat an implementer's rebuttal the
same way. Every rebuttal you uphold goes into `UPHELD_REBUTTALS` for each
later round of the same review series.

- **Critical and Important:** one fixer with
  [fixer-prompt.md](fixer-prompt.md) and the complete list (the round's
  review file), then a re-review by a fresh reviewer. Create `.minipowers/sdd/fix-round` before
  the dispatch and delete it as soon as the fixer returns, whatever its
  status, and before you resume a dead one: the plugin's hook denies
  test-file edits while it exists, and ignores a marker older than one
  hour. Re-dispatch the reviewer only once the fixer's
  verification evidence is in the report file. A "test change pending"
  entry in that report (a test the finding called wrong, or a new
  reproducing test) is applied after the marker is gone by one more
  implementer dispatch carrying only that entry (its values per the
  implementer notes). The re-review then covers both
  commits.
- **ask-user:** the reviewer tags a finding ask-user when its smallest
  honest remedy would extend the change (new state, schema, retry or
  persistence machinery, a subsystem), when it contradicts the spec's
  intent, or when a component the spec does not require should be removed.
  Never hand these to a fixer unruled. Batch them into one question for
  the human with your recommendation per item; a finding ruled "fix"
  becomes a plain finding for the next fixer, the rest are dropped or
  amend the spec. Every ruling is a plan amendment. Plan-mandated defects
  and conflicts with the plan's text follow the Pre-Flight Plan Review rule.
- **The spec itself is wrong:** decide it yourself if the fix restores the
  spec's stated intent. Ask the human (one batched question with a
  recommendation) when it changes a published default, a threshold, or an
  output's meaning. Either way, amend the plan, and the spec when its
  stated intent was wrong.
- **Minor:** never a per-task round-trip. Record each in the ledger; the
  final reviewer triages the list for the final fix wave.
- **⚠️ Cannot verify from diff:** resolve each yourself before marking the
  task complete - you hold the cross-task context. A real gap is a failed
  spec review.
- **Declined to judge (final review):** rule on each line the reviewer
  set aside: a real gap becomes a finding for the next fixer, the rest are
  dropped with a one-line reason in the PR body's Risks/deferred section.

### Plan Amendments

The plan describes what was built; the PR review checks the diff against
it. Every deviation from the plan and every human ruling during execution
is appended to the plan's `## Amendments` section: what changed, why,
which task, and the ruling if a human made one. You write the entry. When
a dispatch implements the change, it applies the entry in the same commit
through the prompt's `[AMENDMENT]` block. When nothing in the code changes
(a finding dropped, an escalation, a spec correction), you append it
yourself and commit `docs: amend plan - <what>`; a spec whose stated
intent was wrong is corrected in that same commit. The ledger is scratch
memory and does not record decisions.

### Re-review Rounds

A re-review is a fresh dispatch of the same reviewer template; it never
resumes the reviewer that prescribed the fixes, or it would certify its own
prescription. For a re-review:

- `REVIEW_FILE_PREV`, `N` and `FIX_REPORT_FILE` follow the notes.
- The primary diff is `bash scripts/review-package PREV_HEAD HEAD`, where
  PREV_HEAD is HEAD when the previous review was dispatched, with its
  range; `FULL_DIFF_FILE` is a fresh `bash scripts/review-package BASE
  HEAD`, with `BASE_SHA` and `HEAD_SHA` as its range; BASE is the task's
  (the SHA recorded before its implementer dispatch) for a task re-review
  and the Kickoff BASE for a final re-review.
- If the fixer committed nothing (PREV_HEAD is HEAD), there is no fix
  range and `review-package` exits 3: rule on each rebuttal and
  unresolved item per Handling Findings, and dispatch a re-review only
  once fix commits exist.
- The final reviewer's `CHANGED_FILES` and `SUITE_SHA` follow the notes
  in code-reviewer.md.

A prior finding is **resolved** only when the re-review says so and reports
nothing else in that file. Silence or a reworded finding in the same file
leaves it open. In the final review, a **Reviewed** list that misses a
file of `CHANGED_FILES` is an incomplete review: re-dispatch for exactly
the missing files and merge, never treat the gap as clean.

Stop and ask the human when a re-review finds that fix-round code grew past
what the finding required (the reviewer recommends reverting the round to a
minimal fix) or when three fix rounds have not converged. Never move to
the next task while Critical or Important findings are open.

## Final Review

1. Invoke `/simplify` through the Skill tool if the harness offers it,
   scoped to the branch's code changes, and commit what it changed
   (`git add -u`, `refactor: simplify <area>`). This is the one sanctioned
   controller edit: its output lands before the review so the reviewer
   judges it.
2. If the branch adds a statistical gate or self-check, run it over ~100
   seeds and report the failure rate; 1-2% failures at default config is a
   defect.
3. Run the full suite and lint once at HEAD:
   `bash scripts/run-suite <workspace>/full-suite-<head7>.txt '<cmd>'...`,
   each command one quoted argument, resolved per Project Commands. It
   writes the
   raw output there and a summary beside it
   (`full-suite-<head7>-summary.md`). Exit 1 means a command failed: that
   is input to the next step, not a stop. Check every failure per
   Pre-existing Failures: `pre-existing` ones are reported, not blockers;
   the `introduced` ones become `INTRODUCED` for round 1, where each
   becomes a finding.
4. Run `bash scripts/review-package BASE HEAD` with the base SHA recorded at
   Kickoff.
5. Dispatch exactly one final reviewer with
   [code-reviewer.md](code-reviewer.md) (round 1) from its notes:
   `REVIEW.md` at the repo root as the review policy if it exists, the
   ledger's Minor list, and the suite summary and raw files from step 3.
6. Findings follow Handling Findings and Re-review Rounds: one fixer with
   the complete list, then a fresh re-review that receives that report.
7. Once the loop converges, if fix rounds changed code since step 3, run
   the full suite once more. A failure there that the BASE check marks
   `introduced` is written by you, as a finding in the finding-block format,
   into the next round's final review file; that round takes the next K
   (that of the review file you write) for its fixer `N`, key, and fix
   report, and counts toward the three-round stop. Its fixer reruns only the failing tests and the covering tests
   (`TEST_COMMANDS`), the usual
   fresh re-review of the fix range follows, and no further full run
   follows. The PR's Validation then states that the last full run preceded the final
   fix and names the tests rerun.
8. Run minipowers:verification-before-completion.
9. **Light, unless escalated (see the ledger):** squash the implementation
   commits onto the plan commit:
   ```
   git reset --soft <base SHA>
   git commit -m "<type>: <description>" -m "<Co-Authored-By trailer>"
   ```
   Conventional Commits subject, no body beyond the trailer. Never squash
   with open Critical or Important findings or an unanswered ask-user.
10. Push the branch and open a draft PR. Fill
    [pr-template.md](pr-template.md) for the title and the body, and
    write the body to `.minipowers/sdd/pr-body.md`. Then use the first
    available of: `gh` (authenticated), a GitHub MCP tool, the GitHub
    REST API with a token from the environment, the host's own CLI;
    failing all, print the compare URL, the title, and the body path for
    the human. Never mark it ready, never merge, and never offer to: the
    human reads the PR, marks it ready, and approval is a code owner's
    through branch protection. If there is no remote, say so and stop.

If a review ends without a report, read its findings file first and
re-dispatch only for what it does not cover, handing the file over to be
amended.

## Durable Progress

Conversation memory does not survive compaction; the costliest observed
failure is re-dispatching completed tasks. Keep a ledger at
`.minipowers/sdd/progress.md`:

- At start, read it. Work marked complete is done - never re-dispatch it.
- When a task's review comes back clean, append
  `Task N: complete (commits <base7>..<head7>, review clean)`. Light:
  `Implementation: complete (<base7>..<head7>)`, then one line per review
  round.
- Record Minor findings under a "Minors" heading as they arrive.
- Keep a `Toolchain` heading (the Kickoff check's result or skip) and a
  `Pre-existing` heading (each checked failure, `pre-existing` or
  `introduced`).
- Decisions and deviations are not ledger entries: they go to the plan's
  Amendments (committed) and the PR body.
- After compaction, trust the ledger and `git log` over recollection. If
  `git clean -fdx` destroyed the ledger, recover from `git log`.

## Never

- Skip task review on the heavy tier, or accept a review missing either
  verdict
- Dispatch implementers in parallel - they share one checkout
- Dispatch a subagent into a different worktree than this session's
  (the Agent tool's worktree isolation) - the marker and the ledger live
  under this checkout's root. Running whole sessions in parallel
  worktrees is fine; each has its own
- Make a heavy-tier subagent read the whole plan - hand it its task brief
- Fix a subagent's work yourself - dispatch a fixer; `/simplify` in Final
  Review is the one exception
- Let implementer self-review replace review
- Resume a reviewer across a code change
- Hand an ask-user finding to a fixer
- Run, or let any dispatch run, repo-wide format or lint autofix -
  path-scoped only
- Merge the branch, or leave a deviation out of the plan's Amendments
- Edit or weaken an existing test to make it pass, or let a dispatch do so
- Rebuild a project command from a description, or change one beyond
  appending file paths - copy it per Project Commands, and resolve a make
  target to its recipe's commands
- Write a values file, the ledger, the PR body, a review file, or a plan
  amendment through a shell heredoc, `echo`, or redirection - use the
  Write and Edit tools. That text is arbitrary, and a shell command
  carrying it can stop for approval even when prompts are otherwise
  skipped
- `rm` or `rmdir` a path built from a variable that could be empty -
  guard it as `"${D:?}"` or leave the `mktemp -d` directory in place;
  Claude Code asks for approval on an unguarded one in every mode
