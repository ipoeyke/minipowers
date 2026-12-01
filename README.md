# minipowers

A minimal fork of [obra/superpowers](https://github.com/obra/superpowers) for
Claude Code. Five skills survived the cut. The hooks, the ports to other
harnesses, and most of the process scaffolding did not survive.

Forked from upstream v6.1.1, with selected later changes ported through
v7.0.1; exact commits are pinned under Credit. Upstream history is
preserved in this repo up to the fork point.

Why each skill survived (and nine didn't): see [ANALYSIS.md](ANALYSIS.md).

## Skills

| Skill | What it does |
|---|---|
| **brainstorming** | Capture the idea as a committed `intent.md` in the user's words, then turn it into an approved, committed `spec.md` through one-question-at-a-time dialogue, with the repo's policy skills applied and concerns flagged. Hands off to writing-plans. |
| **writing-plans** | Turn a spec into bite-sized tasks with exact file paths, interfaces, and test intent, read-only until the plan is written. Sets the tier from the task count, takes one approval, commits `plan.md`. |
| **subagent-driven-development** | Execute a committed plan with fresh implementer subagents (one per task, or one for a small plan), adversarial review, and a fix loop in which a fresh reviewer judges every fix round. Deviations are appended to the plan; the change ends as a draft pull request. |
| **test-driven-development** | Red-green-refactor, with the step that matters spelled out: watch the test fail, for the right reason. The rule covers behavior: code with none of its own gets no test of its own. Includes a debugging stop rule (three failed fixes means the problem is architectural). |
| **verification-before-completion** | No success claims without running the verification command in the same message. |

The flow follows Anthropic's
[AI-native SDLC playbook](https://claude.com/resources/articles/the-ai-native-sdlc-playbook)
(published 2026-08-21, read 2026-10-24): each stage ends by committing an artifact the next stage reads, and the
chain of commits is the audit trail.

```
docs/changes/<YYYY-MM-DD-topic>/
  intent.md    the idea in the user's words      brainstorming, committed on confirm
  spec.md      requirements and design           brainstorming, committed on approval
  plan.md      tasks, risks, proof, amendments   writing-plans, committed on approval
the diff                                         subagent-driven-development
the PR         why, changes, validation, risks   subagent-driven-development
```

`docs/changes/` is the playbook's `intent/` home under a clearer name. The
flow is **brainstorming → writing-plans → subagent-driven-development** at
every size. Writing-plans sets the tier from the plan it just wrote:

- **Light** (at most 3 tasks, about 10 files): one implementer for the
  whole plan, no per-task gates, one whole-branch review, one squashed
  commit.
- **Heavy** (anything larger): one implementer and one review per task, a
  commit per task, then the whole-branch review.

Both tiers use TDD inside implementation and verification before every
completion claim. Both reviewers ask of each new test which bug in the
code it covers would make it fail; a test with no answer is a finding
whose fix is deletion. The review loop borrows from
[no-mistakes](https://github.com/kunchenguid/no-mistakes) v1.100.1: a fresh reviewer
every round, fix-round code reviewed as unreviewed new code, findings that
enumerate every sibling site, a coverage record, and ask-user findings for
remedies that would extend the change.

Intent, spec, and plan are the change's record: the plan is amended as the
change is built and all three freeze at merge. Nothing in the codebase may
cite them. `ARCHITECTURE.md` at the repo root is the living map of the
whole repository: brainstorming writes it before any design work when a
repo has none, so it is never shaped around one feature, and every change
that alters what it describes updates it. Subagent model
policy is fixed: implementers run on Sonnet, task reviewers on Opus, and
the final reviewer on the strongest available model (Fable, else Opus).

The in-session final review is the layer before the PR, not the merge
gate. The controller pushes and opens a draft PR; marking it ready is the
human's, and approval is a code owner's through branch protection. The PR
body follows a fixed template written for a reviewer who was not there:
what and why, changes, validation, the fixes the review caught, and risks
or deferred items. A skipped check is stated, and the body makes no claim
about CI. If the repo has a `REVIEW.md` at its root, the final reviewer
runs its passes and respects its nit cap and do-not-report list.

### The one hook: tests are read-only during fix rounds

Fixers are told never to edit an existing test to make it pass. The plugin
backs that with its only hook, a PreToolUse command that
denies `Edit`, `Write`, and `NotebookEdit` on test files while
`.minipowers/sdd/fix-round` exists. Subagent-driven-development creates the
marker before each fixer dispatch and removes it after, so the hook is
inert the rest of the time and injects nothing into context: when no
marker exists it exits with bash builtins only, about 2 ms over bash
startup per edit, and prints nothing. A marker a
crashed run leaves behind expires after one hour, so it can never block
a later session for longer than that. The default
pattern matches `tests/`, `test/`, `__tests__/`, `spec/`, `test_*.*`,
`*_test.*`, `*.test.*`, `*_spec.*`, `*.spec.*`, and `*Test.java` style
names in Java, Kotlin, C#, Swift, and Scala; a repo with another layout
puts one extended regex in `.minipowers/test-pattern`.

## Install

From a local clone:

```
/plugin marketplace add /path/to/minipowers
/plugin install minipowers@minipowers-dev
```

Or straight from GitHub:

```
/plugin marketplace add ipoeyke/minipowers
/plugin install minipowers@minipowers-dev
```

There is no SessionStart hook; the only hook is the fix-round test guard
above. Skills trigger through Claude Code's normal description-based
routing, or explicitly (`/minipowers:brainstorming`, etc.).

## Development

The bash scripts under `skills/subagent-driven-development/scripts/` have
plain bash tests in `tests/scripts/` covering `task-brief`, `run-suite`,
`render-prompt`, and the rendering of the real templates,
sharing helpers from `tests/scripts/lib.sh`. Run all of them with:

```
bash tests/run
```

## What was cut from upstream

Nine skills, the SessionStart hook, and all the packaging for other
harnesses. Three of the nine (requesting-code-review, receiving-code-review,
systematic-debugging) were folded into the surviving skills rather than
deleted outright. The full list and per-skill rationale are in
[ANALYSIS.md](ANALYSIS.md).

## Credit

Everything here is adapted from five sources. Each is pinned to the exact
commit that was read, or to its read date where it has no commits, so the
derivation can be checked.

The skills, their dispatch templates, scripts, and the whole execution
model come from Jesse Vincent's [obra/superpowers](https://github.com/obra/superpowers)
v6.1.1 (commit
[`d884ae0`](https://github.com/obra/superpowers/commit/d884ae04edebef577e82ff7c4e143debd0bbec99),
MIT). Six later changes were ported from v7.0.1 (commit
[`2ce8aa1`](https://github.com/obra/superpowers/commit/2ce8aa15d05bd57213e6f746f953aafb7ded7a8b)):
the no-subagents contract in every dispatch template, the
writing-good-tests reference, review-package range guards, the final
reviewer's vision-document and declined-to-judge rules, the brainstorming
builder check, and `bash` invocation of bundled scripts.

The artifact chain (intent, spec, plan, diff, PR), plan approval, live plan
amendments, the REVIEW.md pass structure, and the no-merge rule follow
Anthropic's [AI-native SDLC playbook](https://claude.com/resources/articles/the-ai-native-sdlc-playbook),
published 2026-08-21 and read 2026-10-24 (the article carries no version
number).

The review loop's fresh-reviewer, sibling-enumeration, coverage-record, and ask-user
rules are adapted from [kunchenguid/no-mistakes](https://github.com/kunchenguid/no-mistakes)
v1.100.1 (commit
[`c80c10f`](https://github.com/kunchenguid/no-mistakes/commit/c80c10f254ebf9a12524ad26b8eeb2f8714e97c4),
MIT).

The `ARCHITECTURE.md` guidance (whole-repository scope, a codemap,
labelled invariants, names instead of links, stable facts only) follows
matklad's [ARCHITECTURE.md](https://matklad.github.io/2021/02/06/ARCHITECTURE.md.html),
published 2021-02-06 and read 2026-11-16. Its section order was checked
against the architecture docs of rust-analyzer, Tauri, esbuild, VS Code,
the Linux crypto API, Neovim, and OXVG as they stood on that date.

Three questioning habits in the brainstorming skill (look up facts instead
of asking, attach a recommended answer to every question, resolve decisions
in dependency order) are adapted from Matt Pocock's
[grilling skill](https://github.com/mattpocock/skills/blob/5beb35b040e3de97e54fa9e386d7e42d15c295c2/skills/productivity/grilling/SKILL.md)
(commit
[`5beb35b`](https://github.com/mattpocock/skills/commit/5beb35b040e3de97e54fa9e386d7e42d15c295c2),
MIT).
