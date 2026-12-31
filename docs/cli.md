# CLI

The `lymph` CLI lives in the separate `cli/` package (`lymph.cli`). The core
never depends on it. It wraps existing Blood commands instead of
reimplementing build, package, or test logic. Commands were verified
against Blood `0.0.22`:

| Lymph command | Delegates to |
|---|---|
| `lymph dev [args...]` | `blood run [args...]` (there is no `blood dev` verb) |
| `lymph test [args...]` | `blood test [args...]` |
| `lymph add <name>` | `blood pkg add <path>` for a built-in library |

Output is inherited from the Blood process and exit codes pass through
unchanged (a process killed by signal `n` maps to `128 + n`). If the Blood
executable cannot be started, the CLI prints a clear message and exits
`127`; usage errors and unknown library names exit `2`.

## Environment

- `LYMPH_BLOOD_PATH` — Blood executable to run (default: `blood` from
  `PATH`).
- `LYMPH_HOME` — path, relative to the current directory, of the Lymph
  checkout used by `lymph add` (default: `.`).

## `lymph add`

Built-in catalog: `core`, `provider-openai`, `tools`, `mcp`. Unknown names
are rejected before Blood is invoked. `blood pkg add` requires a clean
relative path inside a Blood workspace, so the project must live in a
workspace that contains the Lymph packages as relative subdirectories (for
example a Lymph checkout itself, with `LYMPH_HOME` set appropriately from
the member directory you run in). For projects outside such a workspace,
add Lymph with `blood pkg add <git-or-path-spec>` directly.

## Tests

`cli/cli_tests.blood` runs against the fake Blood executable
`cli/fake_blood.sh`, which logs its arguments and exits with a chosen code.
The tests prove argument delegation, exit-code propagation, the `add`
catalog, and the missing-executable failure. Build the real CLI with
`blood build` in the `cli/` package.
