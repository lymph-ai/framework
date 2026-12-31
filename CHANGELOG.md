# Changelog

All notable changes to Lymph are documented here. Lymph is experimental
and follows semantic versioning loosely while pre-`1.0`.

## [0.1.0] - 2026-12-30

First public release candidate, built on Blood `0.0.22` (pre-alpha).

### Added

- **Core (`lymph`)**: typed messages/tool calls with validated invariants,
  blocking `Model` service with scripted fake, `generate_text`, typed
  errors with actionable hints, and `generate_object` structured output
  with strict validation and bounded retries.
- **Tools**: typed tool handlers with manual `ToolArgs` JSON schemas,
  mandatory side-effect classes (fail-closed `Unknown`), `ToolRegistry`
  service, bounded agent loop (`max_steps`, `max_tool_calls`, token cap,
  wall-clock timeout) with error-tool-result continuation, and fail-closed
  approval (`Approver.Deny`/`AllowAll`/`Fake`).
- **Provider**: the single `v0.1` OpenAI-compatible provider over a
  loopback-only plain-HTTP transport (timeouts, response-size caps,
  tool-call/usage/stop-reason mapping). Non-loopback and `https://` URLs
  are rejected; use a local TLS proxy for remote endpoints.
- **Tools package (`lymph.tools`)**: pure `add`, read-only `word_count`,
  and workspace-confined `file_read`/`file_write`.
- **MCP client (`lymph.mcp`)**: stdio JSON-RPC client with tool listing
  and calls bridged into `ToolRegistry` (server-prefixed names), always
  side-effecting/approval-required, with timeouts and size limits. Ships a
  fake MCP server used by the tests.
- **CLI (`lymph.cli`)**: `lymph dev` (wraps `blood run`), `lymph test`
  (wraps `blood test`), and `lymph add <name>` (wraps `blood pkg add`);
  exit codes pass through.
- **Examples & docs**: quickstart/agent/structured examples (offline fake
  paths), quick-start guide, API reference, provider/MCP/CLI docs,
  security review, performance baseline, and release-candidate report.
- **Hardening**: seeded property tests (message round-trips, schema
  properties, exact retry/step bounds), security review, and a recorded
  performance baseline.

### Known limitations

- Experimental, pre-alpha toolchain; APIs may change.
- No streaming in `v0.1` (additive path documented in `docs/streaming.md`).
- One provider only (OpenAI-compatible); no second provider.
- No Blood TLS anywhere (unaudited): loopback HTTP or a local TLS proxy
  only.
- MCP stdio transport only (HTTP transport is a later goal).
- The official Blood `http` package fetch hangs on this toolchain; the
  provider uses the documented localhost HTTP/1.1 transport instead
  (see `docs/blood-issues.md`).

### Planned (future work)

- Streaming service, a second provider, MCP HTTP transport, and a
  published package registry/dependency source beyond workspace path
  dependencies.
