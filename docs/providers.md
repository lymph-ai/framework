# Providers

Lymph `v0.1` has one provider package: `providers/openai_compatible`
(package `lymph.provider.openai_compatible`). It maps core `lymph.Request`
values to the OpenAI chat-completions JSON format and maps responses back to
`lymph.Response`.

## Security boundary

The provider never uses Blood TLS, because Blood's cryptography/TLS are
pre-alpha and unaudited. It speaks plain HTTP/1.1 and accepts only loopback
base URLs:

- `http://127.0.0.1:<port>/...`
- `http://localhost:<port>/...`
- `http://[::1]:<port>/...`

The following are rejected with `lymph.Error.InvalidRequest` before any
connection is attempted:

- `https://` URLs (use a local TLS proxy if the upstream endpoint requires TLS)
- non-loopback hosts, `0.0.0.0`, and userinfo such as `http://user:pass@...`
- query strings, fragments, malformed ports, and empty models
- API keys containing CR/LF

API keys are sent only in the `Authorization: Bearer ...` header for loopback
requests. Keys and request headers are never logged by this package.

## Configuration

```blood
let config = Config.new("http://127.0.0.1:8080/v1", "local-model")
config.api_key = .Some("your-key")       // optional
config.timeout_ms = 30_000               // default 30 seconds, max 24 hours
config.max_response_bytes = 1_048_576    // default 1 MiB, max 64 MiB
```

`Config` fields and defaults:

| Field | Default | Meaning |
|---|---|---|
| `base_url` | required | Loopback `http://` base URL; `/chat/completions` is appended |
| `model` | required | Model name sent in the request body |
| `api_key` | `.None` | Optional bearer token |
| `timeout_ms` | `30_000` | Connect, send, and receive timeout in milliseconds |
| `max_response_bytes` | `1_048_576` | Maximum accepted HTTP response size |

`validate_config(config)` (a `fails { lymph.Error }` function — call it with
`?` or inside `try`) rejects non-positive timeouts or limits, oversized limits
above the documented caps, blank models, CR/LF in API keys, and unsafe base
URLs. `parse_base_url` is exposed for callers that want to validate a base URL
directly.

## Wiring the provider

The provider is a `lymph.Model` layer. It needs `std.sys.Net`,
`std.sys.Clock`, and `std.sys.Poll`:

```blood
provide { std.sys.Net.Live, std.sys.Clock.Live, std.sys.Poll.Live } {
    provide { lymph.Model.OpenAICompatible(move config) } {
        let response = lymph.generate_text(
            [lymph.Message.user("Hello")],
            lymph.GenerateOptions { max_output_tokens: .Some(64) },
        )?
        // response.message.content, response.stop_reason, response.usage
    }
}
```

The layer implements `Model.generate`; it does not expose a separate streaming
API in `v0.1` (see `docs/streaming.md`).

## Wire mapping

Requests include `model`, `messages`, optional `tools`, and optional
`max_tokens` / `temperature`:

- System, user, and assistant text become `role` + `content`.
- Assistant tool calls become `tool_calls` with `type: "function"` and a
  JSON-string `arguments` field.
- Tool result messages become `role: "tool"` with `tool_call_id`.
- `ToolSpec.parameters_json` is parsed and sent as a real JSON object in
  `tools[].function.parameters`; invalid JSON is rejected as
  `InvalidRequest` rather than sent as an escaped string.

Responses require `choices[0].message`. Content may be a string or `null`
(`null` becomes `""`). Tool calls preserve `id`, `name`, and the raw
`arguments` JSON string. `finish_reason` maps to `StopReason`:

| Provider `finish_reason` | Lymph `StopReason` |
|---|---|
| `stop` | `Stop` |
| `length` | `Length` |
| `tool_calls`, `function_call` | `ToolCalls` |
| anything else / missing | `Other`, or `ToolCalls` when tool calls are present |

`usage` fields (`prompt_tokens`, `completion_tokens`, `total_tokens`) are
copied when present and default to zero. Malformed JSON, missing choices,
wrong field types, and truncated bodies become `lymph.Error.Provider`;
non-2xx statuses become `Provider` with the HTTP status. Connection failures
become `Transport`, expired deadlines become `Timeout`, and responses above
`max_response_bytes` become `ResponseTooLarge { limit, .. }`.

## HTTP transport limits

The transport is intentionally small and localhost-only, built on
`std.sys.Net` and `std.sys.Poll` because fetching the official `http` package
hung (see `docs/blood-issues.md`). It supports:

- HTTP/1.1 requests with `Connection: close`
- `Content-Length` and chunked response bodies
- connect, send, and receive deadlines via `timeout_ms`
- a hard response-size limit checked while reading

It does **not** support HTTPS, redirects, proxies, compression, or connection
reuse. A caller that needs a remote endpoint must run a local proxy on
loopback.

## Testing

Run the package tests with:

```sh
cd providers/openai_compatible
blood check
blood test
```

Tests use a fake local HTTP server for success, malformed responses, HTTP error
statuses, tool-field preservation, non-loopback rejection, timeout, and
oversized responses. They also unit-test URL validation, wire mapping, config
validation, and HTTP response parsing.

An optional live smoke test is guarded by environment variables and does
nothing (passes cleanly) when they are unset:

```sh
LYMPH_LIVE_BASE_URL=http://127.0.0.1:8080/v1 \
LYMPH_LIVE_MODEL=local-model \
LYMPH_LIVE_API_KEY=optional-key \
blood test
```

Only loopback URLs are accepted by the live test as well.

## Structured output

`lymph.generate_object` (core) sends a `response_format` in the request:
`{"type":"json_object"}` for the default empty schema, or a strict
`json_schema` object wrapping the caller's `schema_json`. The provider
forwards it as a real JSON object and rejects invalid `response_format_json`
with `InvalidRequest` before sending. Retry, decode, and validation behavior
lives in core (see `core/object.blood` tests and `docs/api.md`).
