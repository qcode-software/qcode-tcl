---
applyTo: "**/*.tcl"
---
<!-- Synced centrally; do not edit here. Local changes are overwritten by the next sync. -->

# Tcl source guidance

## Scope
Apply to `*.tcl` files, including embedded SQL, HTML, CSS and JavaScript.

## Functions (procs)
- Use snake_case variables and proc names.
- Use `noun_verb` or `major_minor` names; group by prefix and use namespaces.
- Proc comments. Check that each proc body contains a documentation comment beginning with `#|`.
  Put the comment at the top of the body when suggesting a fix.
- Prefer simple, explicit code.
- Use local temp variables to store intermediate results rather than nesting.
- Proc body length. Flag proc bodies longer than 160 lines. Count the body without the declaration
  or outer braces, trimming blank lines at its edges. Do not include SQL in the line count.
- Line length. Flag lines longer than 130 characters; use `\` for continuation. Count indentation
  and trailing whitespace; count each tab as one character.
- Avoid more than two levels of conditional/loop nesting.
- When changing signatures, find and update callers and tests.
- Do not reuse variables for different purposes or types.
- Indent four spaces.
- Avoid unrelated formatting. Review whitespace only on changed lines.

## Files
- File length. Flag `.tcl` files longer than 800 lines. Count the whole file, including blank
  lines.

## Design
- Use data structures internally; convert to strings at the output boundary.
- Keep responsibilities clear; push decisions to callers when appropriate.
- Handle only specific, expected errors. Do not broadly suppress errors; propagate unexpected
  errors when using `catch`.

## Test coverage
- Created or changed procs and `qc::register` endpoints need `.test` coverage. Read and follow
  `tcl-tests.instructions.md` (in the same directory as this file).

## Reviews
- Prioritise readability, maintainability, nonredundant tests.
- Flag broad error suppression 
- Use the full changed file for file and procedure counts and the repository's test files for
  test matching. Report only violations you can verify.
- Leave an inline comment on the changed line or nearest relevant changed line. Include the
  observed count and the limit for length findings, and suggest a specific fix when possible.
- For each procedure-level violation, leave a separate inline comment on the affected procedure
  declaration or the specific line that violates the rule. Name the procedure in the comment.
  Keep each comment focused on one procedure and one rule, even when several procedures have
  the same issue.
