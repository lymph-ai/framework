# Release candidate notes — v0.1.0 (Stage 10)

## API freeze checklist

- [x] Exported names audited (`grep '^pub '` across core/provider/tools/mcp/cli:
      122 declarations, all intentional public API).
- [x] No placeholder/TODO symbols remain (`agent_placeholder` removed in
      Stage 4, `object_placeholder` in Stage 7, package `smoke()` helpers
      replaced by real implementations).
- [x] Version strings aligned: every `package.blood` is `0.1.0`.
- [x] Message/tool-call invariants, side-effect classes, and error paths are
      covered by tests (core, provider fake server, MCP fake server, CLI
      fake Blood).
- [x] Examples use only public APIs (they are separate packages depending on
      `lymph`/`lymph.tools`/`lymph.provider.openai_compatible`).
- [x] Single v0.1 provider confirmed: OpenAI-compatible only. There is no
      Ollama-specific or second provider.
- [x] Dependency direction verified by `scripts/check-deps.sh` in CI: core
      depends on Blood std only; providers/tools/mcp/cli depend only on core;
      examples depend on public libraries only.

## Fresh-project validation

A clean copy of the tree was exported outside the repository
(`/tmp/lymph-rc/lymph`) and a new app package (`freshapp`) was created
there using only `docs/quick-start.md` and `docs/api.md`:

- `generate_text` pattern with `Model.Fake` (offline path), a typed tool
  agent via `lymph.tools.default_tools()` + `Approver.Deny`, structured
  output via `generate_object`, and provider `Config` validation.
- Result: `blood check` ok, freshapp test passed, `blood build` produced a
  binary that exits `0`.
- The real `lymph.cli` binary was also built and smoked: `help` → 0,
  unknown command → 2, `add` without a name → 2, missing Blood → 127,
  `test` pass-through works.

### Friction points found and fixed

1. **CLI argument shift.** `std.os.args()` excludes the program name, so
   the first CLI build treated the first real argument as the program
   name. Fixed in `cli/main.blood` (index from `0`) and verified with the
   rebuilt binary.
2. **Capability grants.** Depending on Lymph packages requires explicit
   `caps` in each `Dep` (core needs `.Clock`, etc.) and matching ceilings
   in the app manifest. `docs/quick-start.md` now documents the exact
   manifest shape.
3. **`validate_config` signature.** It is a `fails { lymph.Error }`
   function, not a `Result` — the first fresh-app draft assumed `Result`.
   `docs/providers.md` now states the signature and `?` usage.
4. **`blood pkg add` paths.** Absolute/`..` `--path` values are refused;
   the workspace-member layout (step in quick-start) is the documented
   way to consume Lymph from a checkout.

## Known limitations (carried into the release)

- Experimental/pre-alpha: Blood `0.0.22` API may change.
- Streaming is out of scope for `v0.1` (additive path documented in
  `docs/streaming.md`).
- Only the OpenAI-compatible provider; loopback plain HTTP only (use a
  local TLS proxy for remote endpoints). A second provider is future work.
- MCP stdio transport only; HTTP transport is a later goal.
- `blood pkg add http` fetch hangs on this toolchain — the provider uses
  the documented localhost HTTP/1.1 transport instead
  (`docs/blood-issues.md`).

## Gate

`./scripts/ci.sh` passes (dependency check, `blood check`, `blood test`,
docs links) on the release-candidate commit.
