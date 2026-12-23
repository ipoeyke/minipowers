---
name: test-driven-development
description: Use when implementing any feature or bugfix, before writing implementation code
---

# Test-Driven Development (TDD)

## Overview

Write the test first. Watch it fail. Write minimal code to pass.

**Core principle:** If you didn't watch the test fail, you don't know if it
tests the right thing. Tests written after code pass immediately — and passing
immediately proves nothing: they test what you built, not what was required.

**The rule:** no new or changed behavior without a failing test first.
Behavior is what a caller or user can observe: a result, a side effect, an
error, a boundary. Code with no behavior of its own (a constant, a stored
field, a re-export, wiring, config) gets no test of its own: the first
test of the behavior that depends on it covers it. Wrote behavior before
its test? Delete it and start from the test. Throwaway prototypes and
generated code are exempt with your human partner's sign-off.

## Red-Green-Refactor

**Before RED, check existing tests.** If one already catches this break,
write none. If one differs only in values, add a case to it (parameterized
or table-driven). Write a separate test only when the setup, assertion, or
failure mode differs.

**RED — write one minimal failing test.** One behavior, clear name, real code
(mocks only when unavoidable). If the name needs "and", split it.

**Verify RED — run it and watch it fail. Mandatory.** Confirm it FAILS (not
errors), and fails for the RIGHT reason — the feature is missing, not a typo
or import error. This step is where wrong test expectations get caught: a
fixture that can't fail, an assertion that's mathematically unsatisfiable, a
test that passes against current behavior. If the test passes immediately,
it tests existing behavior — fix the test.

**GREEN — write the simplest code that passes.** No extra features, no
speculative options, no "while I'm here" improvements. YAGNI.

**Verify GREEN — run it and watch it pass.** The covering tests still green
(the file or module you changed, not the whole suite), output pristine (no
new warnings). Test fails? Fix the code, not the test.

**REFACTOR — after green only.** Remove duplication, improve names, extract
helpers. Stay green. Then repeat with the next failing test.

## Good Tests

| Quality | Good | Bad |
|---------|------|-----|
| **Minimal** | One thing per test | `test('validates email and domain and whitespace')` |
| **Clear** | Name describes behavior | `test('test1')` |
| **Shows intent** | Demonstrates desired API | Tests the mock, not the code |

## Bug Fixes

A bug fix is a behavior change whose test is the reproduction: write a
test that reproduces the bug, watch it fail on current code, then fix. The
test proves the fix and keeps the bug from returning.

**Before hypothesizing a fix, find the root cause:**
- Read the full error and stack trace; check what changed recently.
- In multi-component systems, instrument the component boundaries (log what
  enters and exits each layer) and run ONCE to see WHERE it breaks, before
  theorizing about WHY.
- **Stop rule: three failed fix attempts means the problem is architectural,
  not local.** Each fix revealing a new symptom elsewhere is the signature.
  Stop patching, question the design with your human partner.

## When Stuck

| Problem | Solution |
|---------|----------|
| Don't know how to test | Write the wished-for API; write the assertion first |
| Test too complicated | Design too complicated — simplify the interface |
| Must mock everything | Code too coupled — inject dependencies |
| Test setup huge | Extract helpers; still complex? simplify the design |

## Writing Good Tests

When writing or changing any test, adding a mock, or adding a test helper,
read [writing-good-tests.md](writing-good-tests.md): name the production
change that would make the test fail before writing it, derive expected
values by hand, never assert on mock behavior, keep test-only code out of
production classes, and run the mutation check both ways before finishing.
