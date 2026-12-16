---
applyTo: "**/*.test"
---
<!-- Synced centrally; do not edit here. Local changes are overwritten by the next sync. -->

# Tcl test guidance

## Scope

Apply when writing or reviewing `*.test` files. Use the repository's Tcltest setup and follow
existing conventions for test data, fixtures and execution.

## Style

- Use snake_case variables and indent four spaces. Keep setup and assertions easy to read.
- Flag lines longer than 130 characters. Count indentation and trailing whitespace, and count
  each tab as one character.

## Test cases
- Ensure created/changed procs and `qc::register` endpoints have `.test` coverage. Find at least
  one matching Tcl test definition in the test directory (usually `test/`). Look recursively in
  `*.test` files for the exact declared procedure name, including any namespace, followed by a
  numeric suffix such as `-1` or `-1.0`.
- Use the minimum cases to execute every reachable executable line and cover every branch
  outcome and return path in the target proc.
- Inspect existing tests first; reuse or update before adding.
- Each added case must cover an uncovered line, branch outcome or return path, unless explicitly
  requested to reproduce a bug.
- Assert expected results or behaviour; execution alone is insufficient.
- Report unreachable or untested code.
- Name tests `proc_name-N`; fully qualify namespaced procs. Endpoint names may begin with
  `$http_method-`.
- Use setup/cleanup to isolate data and restore state. Follow transaction/rollback conventions.
- Run relevant tests. Distinguish passed, failed and not run.
- Claim measured coverage only with tooling; otherwise say it was assessed from code.
- Repeat or broaden checks only when changes, failures or unresolved concerns justify it.
