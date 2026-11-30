# Architecture

## Overview

minipowers is a Claude Code plugin: a set of skills, prompt templates,
shell scripts and one hook that steer a coding session through a fixed
development flow. Its input is a user's idea in a repository; its output
is a committed record of that change (intent, spec, plan), the code
commits, and a draft pull request. It contains no runtime code of its
own beyond bash scripts and a hook; everything else is Markdown
the model reads.

It is not a library, a CLI, or a CI system. It never merges, and it does
not replace the harness's own features (worktrees, task tracking, skill
routing).

## How it runs

```
brainstorming ──> writing-plans ──> subagent-driven-development ──> draft PR
 intent.md         plan.md           implementer / reviewer / fixer
 spec.md           (tier set here)   subagents, one controller
```

1. **brainstorming** opens a branch and `docs/changes/<YYYY-MM-DD-topic>/`,
   commits `intent.md`, then designs with the user and commits an
   approved `spec.md`.
2. **writing-plans** reads the spec and the code, writes `plan.md` with
   exact files, interfaces and test intent, sets the light or heavy tier
   from the task count, and commits it on approval.
3. **subagent-driven-development** runs as a controller in the user's
   session. It dispatches fresh subagents (implementer, task reviewer,
   fixer, a fresh re-reviewer per round, a final reviewer), passing work
   between them as files under `.minipowers/sdd/`, then pushes and opens
   a draft PR.
4. **test-driven-development** and **verification-before-completion** are
   invoked inside step 3's dispatches and before every completion claim.

## Entry points

- `.claude-plugin/plugin.json`: the plugin manifest; `marketplace.json`
  beside it lists the plugin for local or GitHub install.
- `skills/*/SKILL.md`: each skill's entry, routed by its `description`
  frontmatter or invoked as `/minipowers:<skill>`.
- `hooks/hooks.json`: registers the only hook, a PreToolUse command.
- Read `skills/subagent-driven-development/SKILL.md` first: it holds the
  execution model the other skills feed.

## Codemap

### `skills/brainstorming`

Turns an idea into `intent.md` and `spec.md`. `architecture-doc.md` is
the guide for this file; `builder-check-prompt.md` is the template for
the one subagent it dispatches, which reads the spec cold. Ends by
invoking writing-plans and invokes no other implementation skill.

### `skills/writing-plans`

Turns a spec into `plan.md`: header sections (Files that change, Risks,
Proof, Global Constraints), numbered `### Task N` sections, and an empty
`## Amendments` section. Read-only except for the plan; probes run in the
session scratchpad. Sets the **Tier** header the controller reads.

### `skills/subagent-driven-development`

The controller process (`SKILL.md`) and the templates it fills for each
dispatch: `implementer-prompt.md`, `task-reviewer-prompt.md`,
`fixer-prompt.md`, `code-reviewer.md` (final reviewer) and
`pr-template.md`. `scripts/` holds the file plumbing:

- `sdd-workspace` resolves and creates `.minipowers/sdd/` with a
  self-ignoring `.gitignore`; `--reset` wipes it.
- `task-brief` writes the plan's Global Constraints and one task's text
  into a brief file.
- `review-package` writes a review file for a commit range: provenance
  leak candidates, commit list, stat, and the diff with wide context.
- `run-suite` runs the full suite's commands and writes the raw output plus a
  mechanical summary.
- `render-prompt` fills a template's prompt block into a workspace file.
  **Invariant:** templates are the only source of subagent rules;
  `render-prompt` holds none.

**Invariant:** `task-brief` and `review-package` resolve the workspace
only through `sdd-workspace`, so the location has one definition.

**Invariant:** scripts are invoked as `bash scripts/<name>`, never
executed directly, because plugin packagers can strip exec bits.

### `skills/test-driven-development`

Red-green-refactor rules, scoped to behavior, plus a debugging stop rule.
`writing-good-tests.md` is its reference for writing tests and mocks.

**Invariant:** nothing in this skill or in
`skills/verification-before-completion` names `docs/changes/` or
`.minipowers/`; both are usable outside the flow.

### `skills/verification-before-completion`

One rule and one evidence table: no success claim without running its
proving command in the same message.

### `hooks`

`protect-tests` denies `Edit`, `Write` and `NotebookEdit` on test files
while `.minipowers/sdd/fix-round` exists and is under an hour old. With
no marker it exits after bash builtins only. A repo overrides the test
path pattern with one regex in `.minipowers/test-pattern`.

**Invariant:** the marker path is the hook's only coupling to the
skills; the hook reads no plan, spec or skill file.

### `tests`

Plain bash tests for `task-brief`, `run-suite`, `render-prompt`, and the
rendering of the real templates, under `tests/scripts/` with fixtures
beside them. `tests/run` runs them all.

### `docs/changes`

The committed records of this repository's own past changes, one
directory per change. History, not current truth.

Out of scope: `ANALYSIS.md` (the review that decided what survived the
fork), `README.md`, `LICENSE`.

## Cross-cutting concerns

**Artifacts.** Durable artifacts are commits on the change branch under
`docs/changes/<id>/`; working files live in the gitignored
`.minipowers/sdd/` and are wiped at the next kickoff. Subagents receive
file paths, not pasted text, which keeps the controller's context small;
their prompts are files too, rendered from the templates.

**Provenance.** Code and commit messages produced by the flow never cite
the intent, spec or plan. `review-package` lists candidate leaks and both
reviewers judge them.

**Model policy.** Implementers and fixers run on the mid tier, task
reviewers on the strong tier, the final reviewer on the strongest
available. Every dispatch sets its model explicitly.

**Test runs.** Implementers and fixers run only scoped tests; the
controller owns full-suite runs, at most twice per cycle, and checks
pre-existing failures one at a time at the base commit.

**Writing style.** Skill text states each rule once in plain wording; no
shouted capitals or tables of forbidden excuses, which misfire on current
models.

## Key decisions

- **Fresh reviewer per task and per round.** The context that wrote code
  misses its own bugs, and a reviewer resumed after a fix would certify
  its own prescription.
- **Files as the handoff between agents.** Pasted text accumulates in the
  controller's context and does not survive compaction; files and the
  `progress.md` ledger do.
- **Tier from the plan, not the spec.** Task count is evidence of size;
  a spec-time guess is not.
- **Draft PR as the terminal state.** Marking ready and approving belong
  to humans through branch protection.
- **Claude Code only.** Ports to other harnesses were cut so the skills
  can rely on Claude Code's Agent tool, hooks and plugin layout.
