# API reference

Lymph `v0.1` API (frozen for the release candidate in Stage 10). Package
`lymph` (core, `namespace lymph`) depends only on Blood's standard library.
Providers, tools, MCP, and the CLI are separate packages.

## Messages and requests

- `Role` — `System`, `User`, `Assistant`, `Tool`.
- `Message { role, content = "", tool_calls = [], tool_call_id = None, is_error = false }`
  Constructors: `Message.system`, `Message.user`,
  `Message.assistant(content, tool_calls)`,
  `Message.tool_result(id, content, is_error)`, `Message.tool_error(id, content)`.
  Invariants enforced by `Request.validate` before any model call:
  tool-result messages must carry a `tool_call_id` matching an earlier
  assistant tool call; assistant messages must not carry a `tool_call_id`;
  non-assistant messages must not carry `tool_calls`; tool call ids are
  non-empty.
- `ToolCall { id, name, arguments_json }` — `arguments_json` is the raw
  JSON argument string from the model, preserved verbatim.
- `Usage { prompt_tokens, completion_tokens, total_tokens }`,
  `StopReason` — `Stop`, `Length`, `ToolCalls`, `Other`.
- `GenerateOptions { max_output_tokens = None, temperature = None }`.
- `Request { messages, tools = [], options = {}, response_format_json = None }`.
- `Response { message, stop_reason = Stop, usage = {} }`.

## Errors

`lymph.Error` variants: `Transport`, `Provider { status, message }`,
`InvalidRequest`, `InvalidOutput { message, attempts }`,
`ToolFailed { name, message }`, `LimitExceeded { limit, value }`,
`ApprovalDenied { tool }`, `Timeout`, `ResponseTooLarge { limit, actual }`.
`Error.message(e)` renders the variant; `Error.hint(e)` returns a safe,
actionable next step. Error text never contains API keys, headers, or raw
payloads.

## generate_text

```blood
lymph.generate_text(messages: Vec<Message>, options: GenerateOptions)
    -> Response needs { lymph.Model } fails { lymph.Error }
```

Validates the request, then calls the blocking `Model.generate` service
once. There is no streaming in `v0.1`; see
[`streaming.md`](streaming.md) for how an additive streaming service can be
introduced later without breaking `Model`.

## Structured output: generate_object\<T\>

```blood
lymph.generate_object<T>(messages, options: ObjectOptions, validate: fn(T) -> bool)
    -> ObjectOutput<T> needs { lymph.Model } fails { lymph.Error }
```

- `ObjectOptions { max_attempts = 3, schema_json = "{}" }` — `schema_json`
  must be a JSON object; the default `{}` requests plain JSON mode, any
  other schema is sent as a strict `json_schema` response format.
- Each attempt is one model call (retry cost is paid per attempt — keep
  `max_attempts` small). Malformed JSON and validator rejection append a
  correction message and retry within the bound; exhaustion fails with
  `InvalidOutput { attempts }`. Raw model output is never echoed into
  errors or follow-up prompts.
- `ObjectOutput<T> { value, attempts, usage }` accumulates usage across
  attempts.

## Tools

- `SideEffect` — `Pure`, `ReadOnly`, `Mutating`, `Unknown`.
  `requires_approval()` is true for `Mutating` and `Unknown`: undeclared
  tools are treated as side-effecting. `SideEffect.from_meta` parses
  `"pure" | "read_only" | "mutating"`, anything else is `Unknown`.
- `ToolSpec { name, description, parameters_json = "{}" }`.
- `Tool` values are created with `Tool.new(spec, effect, call)` or
  `Tool.undeclared(spec, call)`, where `call: fn(str) -> Result<str, Error>`
  is a named handler. Typed handlers decode with
  `lymph.decode_args<T: std.Json>(args_json)` and encode with
  `lymph.encode_result<T: std.Json>(value)`; malformed arguments become a
  typed `ToolFailed` result, never a panic.
- `lymph.typed_tool(name, description, effect, fields, call)` builds the
  spec (including the JSON schema) from `FieldSchema` values:
  `FieldSchema.string/integer/number/boolean/array/object(name)`,
  `.optional(f)`, `.with_default(f, json)`. Argument structs may implement
  the `ToolArgs` trait (`schema_fields`) and pass
  `lymph.args_schema::<T>(dummy)`. Unsupported field types, duplicate or
  empty names, and invalid defaults are refused as `InvalidRequest`.
- `ToolRegistry` service — `specs()`, `side_effect(name)`, `call(name, args)`.
  `ToolRegistry.Simple(Vec<Tool>)` is the in-memory layer. The MCP package
  provides `ToolRegistry.Mcp` / `ToolRegistry.Combined` layers over the
  same service.
- `lymph.tools` (separate package): `default_tools()` (pure `add`,
  read-only `word_count`) and the workspace-confined `ToolRegistry.Files`
  layer (`file_read` read-only, `file_write` mutating).

## Agent loop and approval

```blood
lymph.run_agent(messages, limits: AgentLimits, options: GenerateOptions)
    -> Response needs { lymph.Model, lymph.ToolRegistry, lymph.Approver, std.sys.Clock }
    fails { lymph.Error }
```

`AgentLimits { max_steps = 10, max_tool_calls = 20, max_output_tokens = None, timeout_ms = None }`.
The loop calls the model, executes requested tools in order, appends tool
results preserving `tool_call_id`, and repeats until the model answers
without tool calls. Unknown tools, malformed arguments, tool failures, and
denied approvals become **error tool results** (`is_error: true`) and the
loop continues within limits; exceeding a limit or a fatal model/transport
error aborts with a typed error.

`Approver` service — `approve(tool, args_json) -> bool`:
`Approver.Deny` (always false; the safe default to wire explicitly),
`Approver.AllowAll` (explicit opt-in only), and `Approver.Fake` (scripted,
records requests, for tests).

## Provider, MCP, CLI

- Provider: `lymph.provider.openai_compatible` — see
  [`providers.md`](providers.md). It is the only `v0.1` provider; a second
  provider is future work.
- MCP: `lymph.mcp` — see [`mcp.md`](mcp.md).
- CLI: `lymph.cli` — see [`cli.md`](cli.md).

Streaming is out of scope for `v0.1` (see [`streaming.md`](streaming.md)).
