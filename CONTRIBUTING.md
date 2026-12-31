# Contributing to Lymph

Lymph is experimental and built on Blood `0.0.22` (pinned in
`workspace.blood`). Please read the experimental warning in
[`README.md`](README.md) and the safety rules in
[`SECURITY.md`](SECURITY.md) before contributing.

## Setup

```sh
blood --help            # Blood 0.0.22 must be on PATH
./scripts/ci.sh         # dependency check + blood check + blood test + docs links
```

The gate needs no network and no API key: provider and MCP tests use fake
local servers, and examples run offline against the scripted fake model.

## Development rules

- **Package layout is fixed**: `core` depends only on Blood std;
  providers/tools/mcp/cli depend only on core; examples use public APIs
  only. `scripts/check-deps.sh` enforces this in CI.
- **One package per responsibility, small files, tests next to code**
  (`*_tests.blood` beside the module they cover).
- **Security rules are not negotiable**: loopback-only provider URLs, no
  secrets over Blood TLS, fail-closed tool approval (undeclared = Unknown
  = side-effecting), MCP tools always approval-required, bounded IO
  everywhere. A change that needs to relax one of these needs maintainer
  discussion first.
- **Never document untested features as working.** Anything not yet
  implemented and tested must be marked **Planned** in docs/README.
- Record Blood toolchain limitations you hit in
  [`docs/blood-issues.md`](docs/blood-issues.md) with a minimal
  reproduction, and add a short note to [`docs/progress.md`](docs/progress.md)
  for stage work.
- Keep the stage gate green: `blood check`, `blood test`, docs links.
  Commit messages for staged work look like
  `Stage N: <summary>`.

## Reporting bugs

Include the Blood version (`blood --help`), the exact command run, and a
minimal reproduction. For security issues, follow
[`SECURITY.md`](SECURITY.md) instead of opening a public issue.
