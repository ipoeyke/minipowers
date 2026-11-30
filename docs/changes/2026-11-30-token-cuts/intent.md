# Intent: token-cuts
Author: ipoeyke. Status: accepted.

## Problem
Subagent-driven-development spends tokens on working files and prompts that no reader needs. Re-reviews re-read whole ranges, the controller re-emits full templates on every dispatch, and reviewers read raw suite output. On large repos, full-suite runs also cost a lot of wall-clock time.

## Proposed outcome
Cut token usage and full-suite runs without lowering review quality, through six audited changes:
1. Re-reviews read the fix-range diff first, with the full range, spec and plan available as paths to open on demand.
2. A render script writes each filled prompt into `.minipowers/sdd/`, and each dispatch says to read it in full.
3. The final reviewer gets a mechanical suite summary (exit codes, tail, warning/deprecation/skip counts) plus the raw path.
4. `task-brief` adds Global Constraints to every brief and fixes its end-of-plan and nested-fence bugs.
5. Reviewers drop the Strengths section, and the final reviewer's reply is limited to the summary and the file path.
6. Fixers write one report file per round, with upheld rebuttals carried forward.

Full-suite runs per cycle drop to at most two: one before the final review and one after the fixes converge. Fix rounds never rerun the full suite.

## Affected users and systems
Anyone running minipowers' subagent-driven-development, mainly on large repos. Touches the SDD skill, its prompt templates and scripts, the PR template, and possibly writing-plans.

## Constraints
- Do not rerun the full suite per fix round: it wastes time on large repos.
- Drop the full-suite baseline at kickoff. Kickoff keeps lint, type-check and one test file as a toolchain check. A failure found later is checked against the base commit by running only the failing tests there.
- Re-reviewers judge fix commits by the fixer's scoped evidence and are told the suite output predates the fixes.
- A red result in the closing run becomes a fix-round finding with scoped re-runs only. The PR then states that the last full run preceded the final fix.

## Open questions
- Implementers lose the list of failures that predate their work. Is a red scoped test they did not write reported as a concern, or checked at the base commit by the implementer?
- Does the render script replace the templates as the source of the rules, or only fill them?
