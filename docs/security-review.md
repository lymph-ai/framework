# Security review (Stage 9)

Scope: secret handling, error/log redaction, URL validation, approval
bypasses, undeclared side-effect handling, untrusted tool/model output,
denial-of-service bounds, and package capabilities/dependencies.

## Findings and controls

| Area | Control | Evidence |
|---|---|---|
| Secrets over TLS | Provider speaks plain HTTP to loopback only; `https://`, non-loopback hosts, userinfo, query/fragment URLs are rejected before connecting. No Blood TLS is used anywhere. | `providers/openai_compatible/url.blood`; URL tests; `docs/providers.md` |
| Secret leakage in errors/logs | Provider never logs headers or keys; API keys with CR/LF are rejected. Core errors carry fixed safe messages; `Error.hint` contains no payload data. MCP errors do not echo raw payloads (a server `error.message`, bounded by the message-size limit, is the one reflected string — treat server text as untrusted). | Provider smoke tests; `core/smoke_tests.blood` hint test |
| Approval bypass | Agent requires approval for every tool whose class `requires_approval()` (`Mutating`, `Unknown`). MCP bridge always reports `Unknown`. Undeclared local tools are `Unknown` via `Tool.undeclared`. | `core/agent_tests.blood`; `mcp/client_tests.blood` agent test |
| Undeclared side effects | No read-only default anywhere: registry default, `SideEffect.from_meta` fallback, and MCP bridge all fail closed to `Unknown`. | `core/tool_tests.blood` |
| Untrusted model output | Tool names must match a registered spec or the call becomes an error tool result and is never executed; arguments decode typed (`std.Json`) with malformed JSON becoming a tool failure, not a trap; structured output validates before returning and never echoes raw output into prompts/errors. | Agent/object tests |
| Untrusted MCP servers | Direct spawn (no shell), initialize handshake, id-matched responses, per-request timeout and max message size, prefixed tool names, always-approval. Server-declared hints ignored. | `mcp/client_tests.blood` (malformed, slow, huge modes) |
| File tools | Confined to a configured workspace: absolute paths, `..` traversal, and symlink escapes (including write-to-new-file parent resolution) are rejected; reads capped at 1 MiB. | `tools/tools_tests.blood` |
| DoS bounds | Agent: `max_steps`, `max_tool_calls`, output-token cap, wall-clock timeout (checked every iteration, incl. denial continuations). Provider: connect/send/receive timeouts + response cap. MCP: timeout + size cap per request. CLI/game: no unbounded loops introduced. | Agent/property tests; provider/MCP tests |
| Dependencies & capabilities | Core depends only on Blood std (caps: `.Clock`). Provider: `.Clock,.Net`. Tools: `.Clock,.Fs`. MCP: `.Clock,.Process`. CLI: `.Clock,.Env,.Fs,.Process,.Stdio`. `scripts/check-deps.sh` enforces dependency direction in CI. | `scripts/check-deps.sh` |

## Residual risks / accepted decisions

- Remote endpoints require a user-operated loopback TLS proxy; Lymph itself
  never terminates TLS.
- Local tool handlers are trusted code chosen by the developer; their
  result sizes are the handler's responsibility (MCP results are bounded).
- A malicious MCP server can still return misleading tool *content* to the
  model; approval for side effects and size/time bounds limit impact, and
  content is model-visible only, never executed.
- No rate limiting or cost budgeting beyond attempt/step limits; callers
  control retries (`generate_object` attempts, agent limits).

No open high-severity findings at Stage 9. Fixes made during the stages
are covered by the regression tests listed above.
