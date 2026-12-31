# Progress Notes

## Stage 1 — Foundation
- Created the pinned Blood `0.0.22` workspace with `core`, `providers/openai_compatible`,
  `tools`, `mcp`, `cli`, and three example packages.
- Added skeleton files and passing smoke tests in every package.
- Diagnosed the `blood pkg add http` timeout in `docs/blood-issues.md` and recorded
  the approved localhost-only HTTP/1.1 fallback plan.
- Added `scripts/check-deps.sh`, `scripts/ci.sh`, and GitHub Actions CI.
- Verified dependency check passes and fails on an injected forbidden core dependency.

## Stage 2 — Core
- Implemented core message types (`Role`, `Message`, `ToolCall`, `ToolResult`,
  `Usage`, `StopReason`, `GenerateOptions`, `Request`, `Response`) and typed
  `lymph.Error` with JSON derives.
- Implemented message validation and `generate_text` over the `Model` service,
  plus a scripted `Model.Fake` backed by shared mutable state for tests.
- Added JSON round-trip tests for full multi-step tool conversations and
  deterministic fake-model tests for success, error propagation, request
  recording, malformed requests, and message invariants.
- Added `docs/streaming.md` confirming that streaming can be added later as an
  optional additive service without changing `Model.generate` or v0.1 shapes.
- Documented Blood layer-capture and ownership findings in `docs/blood-issues.md`.

## Stage 3 — OpenAI-compatible provider
- Implemented the loopback-only HTTP/1.1 transport in
  `providers/openai_compatible/http.blood` using `std.sys.Net` and
  `std.sys.Poll` with connect/send/receive timeouts, size limits, chunked and
  `Content-Length` decoding, and no TLS or key logging.
- Implemented base-URL/config validation, chat-completions request mapping
  (including real JSON tool parameters and tool call/result messages), response
  parsing (usage, stop reasons, tool calls, provider errors), and the
  `Model.OpenAICompatible` layer.
- Added unit tests for URL/config validation, wire mapping, and HTTP parsing,
  plus fake-local-server tests for success, tool preservation, malformed JSON,
  HTTP errors, non-loopback rejection, timeout, and oversized responses. Added
  an optional live smoke test guarded by `LYMPH_LIVE_*` environment variables.
- Wrote `docs/providers.md` and recorded the `std.sys.Poll`/FFI and ownership
  findings in `docs/blood-issues.md`.

## Stage 4 — Agents
- Ran the heterogeneous typed-tools spike first and kept it as a regression
  test: `add` and `shout` tools with different argument/result/error types
  run in one Agent against the scripted fake model.
- Implemented typed tool schemas (`FieldSchema`/`ToolArgs`/
  `tool_parameters_json`), `Tool` values with erased JSON handlers and
  mandatory side-effect classes, the `ToolRegistry` service with a
  `ToolRegistry.Simple` layer, and fail-closed approval (`Approver.Deny`
  default, `AllowAll`/`Fake` for tests).
- Implemented the bounded agent loop (`run_agent`) with `max_steps`,
  `max_tool_calls`, output-token cap, and wall-clock timeout limits; unknown
  tools, malformed arguments, tool failures, and denied approvals become
  error tool results and the loop continues within limits.
- Added the optional `lymph.tools` package: pure `add`, read-only
  `word_count`, and workspace-confined `file_read`/`file_write` tools that
  reject absolute paths, `..` traversal, and symlink escapes (tested).
- Fixed `Message.tool_result` dropping the `is_error` flag.

## Stage 5 — MCP client
- Proved the subprocess stdio spike (`cat` echo kept as a regression test)
  and implemented `lymph.mcp` with a stdio JSON-RPC client: `initialize`
  handshake, `tools/list`, `tools/call` with id matching.
- Added per-request timeouts and maximum message sizes with typed
  `Timeout`/`ResponseTooLarge` errors, spawn-config validation, and clean
  process shutdown including layer `defer` cleanup.
- Bridged MCP tools into `ToolRegistry` (`Mcp` and `Combined` layers) with
  server-prefixed names; every MCP tool is side-effecting by default and
  requires approval regardless of server metadata.
- Added the fake MCP server (`mcp/fake_server.py`) and tests for listing,
  calling, malformed responses, timeouts, oversized responses, approval
  denial continuing the agent loop, and mixed local+MCP registries.
- Fixed nanosecond/millisecond deadline handling in the MCP client and the
  agent loop timeout (recorded in `docs/blood-issues.md`).

## Stage 6 — CLI
- Verified Blood 0.0.22 verbs first: there is no `blood dev`, so
  `lymph dev` delegates to `blood run`; `lymph test` delegates to
  `blood test`, and `lymph add <name>` delegates to `blood pkg add <path>`
  for the built-in catalog (`core`, `provider-openai`, `tools`, `mcp`).
- Implemented `lymph.cli` with inherited stdio pass-through, exit-code
  propagation (signals map to 128+n), clear missing-Blood (127) and usage /
  unknown-library (2) failures, and `LYMPH_BLOOD_PATH` / `LYMPH_HOME`
  overrides.
- Added fake-Blood tests (`cli/fake_blood.sh`) covering delegation,
  arguments, exit codes, unknown libraries, and missing executables.
- Documented commands and the `blood pkg add` relative-workspace-path
  requirement in `docs/cli.md`.

## Stage 7 — Structured output
- Added `generate_object<T>` with `ObjectOptions { max_attempts, schema_json }`:
  strict JSON decode via `std.Json`, a caller validator function pointer,
  bounded retries that append a correction message, accumulated usage, and a
  typed `InvalidOutput { attempts }` after exhaustion. Diagnostics use safe
  fixed reasons and never echo raw model output.
- Added `Request.response_format_json`; the provider forwards it as a real
  `response_format` JSON object (`json_object` or strict `json_schema`) and
  rejects invalid values as `InvalidRequest`.
- Tests cover first-try success, malformed-then-valid, validator rejection,
  exhaustion at the exact bound, bad/zero options rejected before any model
  call, schema forwarding with the fake model, wire mapping, and an
  end-to-end provider fake-server exchange.

## Stage 8 — Developer experience
- Rewrote all three examples as runnable public-API demos with real tests:
  quickstart `generate_text` (offline fake path), typed tool agent loop with
  the pure `add` tool and deny-by-default approver, and structured output
  with schema + validator. Examples are workspace members covered by CI.
- Wrote `docs/quick-start.md` (setup, offline path, local endpoint, live
  smoke env) and `docs/api.md` (messages/invariants, errors, generate_text,
  generate_object, tools, agent limits, approval, provider/MCP/CLI links).
- Added actionable, secret-free `Error.hint` guidance per error variant.
- Added `scripts/check-docs-links.sh` to the CI gate (verified it fails on
  a broken link and passes on the current docs).

## Stage 9 — Hardening
- Added deterministic seeded property tests (`core/property_tests.blood`):
  message JSON round-trips preserving tool-call invariants, schema
  required-count properties, typed-args round-trips, exact retry bounds,
  exact agent step limits, and denial-continuation still stopping at
  limits. (`pkg/verify` is not available for this workspace on Blood
  0.0.22, so seeded loops are the fallback, as the roadmap allows.)
- Added micro-benchmark tests and recorded the baseline in
  `docs/performance.md` (commands, environment, wall times, loop counts).
- Wrote `docs/security-review.md`: loopback-only transport, fail-closed
  approval (incl. MCP-always-Unknown), confined file tools, DoS bounds,
  secret-safe errors, and capability review. No open high-severity
  findings.
- Re-confirmed the streaming compatibility boundary in
  `docs/streaming.md` against the current `Model`/`Request` shapes.

## Stage 10 — Release candidate
- Froze the v0.1 API: audited 122 public declarations, removed/verified no
  placeholders remain, aligned all package versions at 0.1.0, and confirmed
  the single OpenAI-compatible provider.
- Validated a fresh project outside the repo from docs alone (fake-model
  agent + structured output + provider config): `blood check`/`blood test`
  pass and the built binary exits 0. Also built and smoked the real
  `lymph.cli` binary.
- Friction fixed: CLI `std.os.args()` off-by-one (args exclude argv0),
  documented capability grants for app manifests, and the `validate_config`
  fails-style signature. Full report in `docs/release-candidate.md`.

## Stage 11 — Public release files (no publish)
- Added `LICENSE` (MIT), `CHANGELOG.md` (v0.1.0), `CONTRIBUTING.md`, and
  `SECURITY.md` (Blood TLS warning and secret-handling policy).
- Finalized README (experimental warning, Why Lymph, quick start, safety
  notes, license) and the release-candidate report.
- No push, tag, or publication was performed; that step requires explicit
  maintainer approval (see `docs/release-candidate.md`).
