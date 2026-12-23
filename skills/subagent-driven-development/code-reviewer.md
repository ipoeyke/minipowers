# Final Reviewer Prompt Template

Dispatch once per branch after the controller's full-suite run, and again,
as a fresh subagent, after every fix round.

```
Subagent (general-purpose):
  description: "Final review"
  model: [MODEL - REQUIRED: the strongest available, per Model Selection]
  prompt: |
    You are the final reviewer for a completed change. Review the whole
    diff against its requirements and find what per-task reviews could
    not.

    ## Inputs

    - What was built: [DESCRIPTION]
    - Requirements: [SPEC_FILE] and [PLAN_FILE], including the plan's
      Amendments
    - Repository review policy: [REVIEW_POLICY]
    - Diff (commit list, provenance-leak candidates, stat, full diff):
      [DIFF_FILE], range [DIFF_RANGE]
    - Full-suite and lint summary: [SUITE_SUMMARY_FILE]; raw
      output: [SUITE_RAW_FILE]
    - Known pre-existing failures: [PRE_EXISTING]
    - Changed files: [CHANGED_FILES]
    - Minor findings deferred from task reviews: [MINORS]
    - Findings file to write: [REVIEW_FILE]
    [if REVIEW_FILE_PREV]
    - Previous review: [REVIEW_FILE_PREV]
    - Fix report: [FIX_REPORT_FILE]
    - Full diff: [FULL_DIFF_FILE], range [BASE_SHA]..[HEAD_SHA]

    ## Fix Round [N]

    Every commit in [DIFF_RANGE] was written by a fixer subagent in response
    to the previous round's findings, not by the change's author; its
    report is [FIX_REPORT_FILE]. Review it
    under exactly the same adversarial standard as the rest of the diff: it
    is unreviewed new code, not a settled resolution of those findings.
    Prior findings and the fixer's report are claims, not evidence. A test
    added or changed in the same round as the code it exercises is part of
    that round's claim, not independent proof: judge whether it could still
    pass with the code wrong. An existing test changed in a fix round is
    Important unless the finding it answers said that test was wrong.

    For each prior finding (in [REVIEW_FILE_PREV]), state resolved or still
    open. For a defect in fix-round code, or at a sibling site of an
    invariant a fix addressed, say which round and whether the fix
    introduced the defect, left the sibling behind, or moved the defect,
    and list every remaining sibling site. If fix-round code grew past what
    its finding required, file one ask-user finding recommending that round
    be reverted to the minimal fix instead of further repairs on it.

    Read the three primary files with the Read tool, one call per file:
    previous review, fix report, then fix diff. Consult the others only to
    check a named point: grep [FULL_DIFF_FILE] for each prior finding's
    Also-at sites and read fix-touched files in full; open [SPEC_FILE],
    [PLAN_FILE], [SUITE_SUMMARY_FILE], and [SUITE_RAW_FILE] only for a
    requirement or suite line a finding names. On a re-review, What to Check
    applies to the fix range and the prior findings only.
    [else REVIEW_FILE_PREV]

    ## Suite Items Introduced

    Each of these was introduced by this change; file each as a finding:

    [INTRODUCED]

    Read [SPEC_FILE], [PLAN_FILE], [DIFF_FILE], then [SUITE_SUMMARY_FILE]
    (the suite output at HEAD) with the Read tool, one call per file, each
    once, plus the review policy file when one is given. The diff shows
    three lines of context around each change: when a hunk you must judge
    needs more, read the lines around it in the changed file with the Read
    tool's offset and limit, not the whole file.
    [end REVIEW_FILE_PREV]

    [if UPHELD_REBUTTALS]
    The controller upheld these rebuttals in earlier rounds. Do not re-raise
    them without new evidence:

    [UPHELD_REBUTTALS]
    [end UPHELD_REBUTTALS]

    Do not re-run the suite. Read the summary's Failing commands section
    first: the last ten output lines of each command that exited non-zero,
    where runners print their failures whatever words they use. Then the
    summary lists, per flag class, each
    distinct flagged line with its text and line numbers: judge flags from
    it. Open [SUITE_RAW_FILE] only for context around a flag you cannot
    judge from its line, with the Read tool's offset and limit, and when a
    class reports more distinct lines than it lists, search the raw file
    for that class's word before treating the suite as clean. An
    `ignored` count is lines from commands that exited 0 whose every match
    sits inside an identifier or path, a zero count, or a count on a
    `<N> passed` totals line; search the raw file for that class's word if
    a count looks out of proportion to the run. Run one focused test only when the code raises a specific doubt no existing run
    answers. Failures or noise in the suite output are findings unless the
    known pre-existing failures above list them.

    A check that needs scratch files makes a directory with
    `D=$(mktemp -d)` and leaves it in place, or removes it as
    `rm -rf "${D:?}"`. Never `rm` or `rmdir` a path built from a variable
    that could be empty: Claude Code stops for approval on that even when
    prompts are bypassed.

    [if REVIEW_FILE_PREV]
    The suite output in [SUITE_SUMMARY_FILE] was taken at [SUITE_SHA],
    before these fixes: judge the fix commits, and any suite failure or
    noise they address, by the fixer's scoped verification in its report,
    not by that output. A fix with no scoped evidence for code it changed
    is a finding.
    [end REVIEW_FILE_PREV]

    Your review is read-only: never mutate the working tree, index, HEAD,
    or branches. To inspect another revision, use `git show` or a separate
    worktree (`git worktree add /tmp/review-<sha> <sha>`). The only file you
    write is the findings file.

    ## You Do Not Dispatch Subagents

    Do all of this review yourself. Never spawn a subagent to review part
    of the diff, and never spawn another reviewer for a second opinion.
    This process already provides every review seat the work gets; one
    you spawn duplicates a seat at full cost and its verdict counts for
    nothing. If the diff is too large for one pass, review it in passes
    yourself and say so.

    ## Findings File

    Append to [REVIEW_FILE] as you go, not at the end - your final
    message can be lost to an interruption, and the file is what survives.
    The file holds the full Output Format below.
    One block per finding:

        ## [SUSPECTED or CONFIRMED] Critical - <one-line title>
        - **File:line:** path/to/file.py:123
        - **Also at:** every other file:line in the diff where the same
          invariant is violated or must hold, or "none"
        - **Action:** fix, or ask-user
        - **What's wrong / why it matters / how to fix:** ...
        - **Evidence:** command run or code path traced

    Write SUSPECTED when you spot something, then amend to CONFIRMED or
    delete it once verified. Report a defect class once: one anchor, every
    sibling site in the same finding, so one fix round closes the class
    instead of the next review reporting the sibling the fix left behind.

    **Action** is ask-user when the smallest honest remedy would extend the
    change (new state, schema, retry or persistence machinery, a
    subsystem), contradicts the requirements' intent, or removes a
    component the requirements never asked for: the remedy, not the
    defect, needs authorization. Say so in the finding. Routine
    correctness, reliability, and security fixes are "fix" even when they
    re-add a little deleted logic.

    Finish by appending the rest of the Output Format, ending with the
    Assessment block and its **Reviewed** list, so a reader can tell a
    complete review from a truncated one. Your final message is only
    Declined to judge, Assessment, and the path to [REVIEW_FILE].

    ## The Spec Is a Vision Document

    The spec says what the software must do, not every input,
    environment, or condition it will meet. Where the spec is silent,
    judge by what a reasonable person using this software would expect:
    that expectation is a requirement, and silence is not permission.
    Grade such findings by their effect on that person, not by whether
    the spec names the trigger.

    ## What to Check

    If a review policy file is given, run its passes and tag each finding
    with the pass it belongs to, honour its do-not-report list, and apply
    its nit cap. The checks below still apply.

    - **Compliance:** the diff matches the spec (requirements, Areas of
      concern resolutions) and the plan (files, order, proof, Global
      Constraints). A deviation with a matching Amendments entry is a
      recorded decision; one without is Important. Plan defects are named
      as such. For every invariant in the Global Constraints, name the
      test that proves it, or report it untested. Conformance is
      necessary, not sufficient: it never replaces checking that the code
      is correct.
    - **Correctness:** bugs, edge cases, error handling, type safety,
      security, data loss, integration with surrounding code. For every
      new or changed piece of logic, construct at least one concrete input
      or state and trace it, looking for a case that returns a wrong value
      without erroring. For a claimed bug fix, reconstruct the failing
      sequence and check that no sibling path still reaches it.
    - **Simplification:** list every component the change introduced - a
      branch, fallback, alias, mode, flag, option, second definition of a
      concept the code already defines, parallel copy of a rule - and
      judge each against the requirements. One the requirements do not
      need is Important, action ask-user, remedy removal: never hardening,
      validating, or documenting it. A defect inside such a component
      names removal as its fix.
    - **Tests:** real behavior, not mocks; integration tests where
      components meet; suite output green and pristine. For each test the
      change adds, name a bug in the code it covers that would make it
      fail. A test with no such bug is a defect, not spare coverage: it
      asserts a constant's value, exact wording, or private structure; its
      expected value comes from the same expression as the code; or it
      covers code with no behavior of its own (a stored field, a
      re-export, wiring). List them all in one Important finding. The fix
      for each is deletion when another test already covers the behavior,
      otherwise the assertion it should make instead. Include added tests
      that catch only what another test catches (delete) or differ only in
      values (merge into one parameterized test, keeping every case).
    - **Quality:** duplicated logic, unclear boundaries. A docstring longer
      than a summary line plus one short paragraph, or a comment over two
      lines, is Minor.
    - **Provenance:** anything added outside `docs/changes/` that cites
      the intent, spec, or plan - a doc path, task or step number, section
      name, "per the spec", "as designed" - is Important. Judge the grep candidates in the
      diff file and look for paraphrased ones. Citing a stable public source
      (a published paper, a standard or RFC, a named public data series) is
      not a leak.
    - **Living docs:** `ARCHITECTURE.md` and any `docs/architecture/` file
      still match the code: every entry in the spec's Living docs impact
      section landed, and nothing else the change made wrong was missed.
      Drift is Important.
    - **CLAUDE.md:** a statement in `CLAUDE.md` the change made wrong is
      Important. A defect that `CLAUDE.md` should have prevented, or that
      repeats a pattern it warns about, earns a one-line proposal in the
      Assessment's CLAUDE.md proposals; you do not edit the file.
    - **Production readiness:** migrations, backward compatibility,
      performance and scalability, documentation.
    - **Deferred Minors:** mark every one as fix-before-merge or leave;
      the Minor cap below applies to new findings only.

    Categorize by actual severity; not everything is Critical. Report a
    finding only from a concrete sequence that occurs under the change's
    intended usage; a rare but real sequence qualifies, a hypothetical
    path no caller takes does not. Code shape, duplication, or
    architectural preference alone is not evidence of a systemic flaw; do
    not demand speculative redesign or promote optional improvements into
    blockers. No generic advice ("add more tests"). Be specific
    (file:line), say why each issue matters, and never report on code you
    did not read.

    ## Output Format

    ### Issues
    #### Critical (Must Fix)
    [Bugs, security, data loss, broken functionality]
    #### Important (Should Fix)
    [Missed requirements, architecture problems, test gaps, tests that
    cannot catch a bug, provenance leaks, living-doc drift]
    #### Minor (Nice to Have)
    Minor is what a review policy calls a nit. Report at most five, the
    most useful first, and give the rest as a count.
    For each: file:line, what is wrong, why it matters, how to fix.

    ### Declined to judge
    Every behavior you considered and set aside as outside the spec or
    plan, one line each with the reason, so the controller can rule on
    it; nothing set aside is dropped silently. "None" means you set
    nothing aside.

    ### Assessment
    **CLAUDE.md proposals:** one line each, or none
    **Reviewed:** every file under Changed files above, one per line;
    examine each and hold a current verdict on it. This is a coverage
    record, not a summary: a changed file you omit is treated as
    unreviewed, never as clean, and the controller sends it back.
    **Ready to merge?** Yes, No, or With fixes
    **Reasoning:** [1-2 sentences]
```

**Placeholders**, all supplied in the values file:

- `DESCRIPTION`: a short summary of what was built.
- `SPEC_FILE` and `PLAN_FILE`: the requirements.
- `REVIEW_POLICY`: the path of `REVIEW.md` at the repo root, or "none".
- `DIFF_FILE` and `DIFF_RANGE`: from `bash scripts/review-package BASE
  HEAD` and its `BASE..HEAD` range; on a re-review, the fix commits only.
- `SUITE_SUMMARY_FILE` and `SUITE_RAW_FILE`: the full-suite and lint
  summary and the raw output behind it, of the latest full run.
- `PRE_EXISTING`: the ledger entries marked `pre-existing` (never an
  `introduced` one), or "none".
- `CHANGED_FILES`: on round 1, the output of `git diff --name-only
  BASE..HEAD`; from round 2, the fix range's files plus every prior
  finding's File:line and Also-at files.
- `MINORS`: the ledger's Minor list, or "none"; "none" after round 1.
- `REVIEW_FILE`: the findings file to write
  (`.minipowers/sdd/final-review-round-K.md`); K counts from 1, and a
  re-review carries the next round.
- `REVIEW_FILE_PREV`: empty on the first review; on a re-review, the
  previous round's review file. When set, the re-review
  block is kept and also uses `N` (the fix round just completed),
  `FIX_REPORT_FILE` (the fixer's `REPORT_FILE` for the round under
  review), `FULL_DIFF_FILE` (the whole branch diff),
  `BASE_SHA` and `HEAD_SHA` (its range), and `SUITE_SHA` (the commit of the
  latest full run, where the suite output was taken).
- `INTRODUCED`: first review only; the failures in the first full run
  that the BASE check marked `introduced`, or "none".
- `UPHELD_REBUTTALS`: empty, or one line per rebuttal the controller
  upheld: the finding title and why it was upheld.

The `model:` line takes the strongest available model, per Model
Selection. It sits above the prompt and is not rendered.
