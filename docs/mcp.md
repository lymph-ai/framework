# MCP client

The `lymph.mcp` package is a separate Model Context Protocol client. It
spawns configured MCP servers over stdio, speaks newline-delimited JSON-RPC
2.0, and exposes their tools through the same `lymph.ToolRegistry` service
as local tools, so one Agent can mix local and MCP tools.

HTTP transport is a later goal and is not included in `v0.1`.

## Safety rules

- **Every MCP tool is untrusted and side-effecting by default.** The bridge
  always reports `SideEffect.Unknown` for MCP tools, so the agent loop
  requires approval before calling one — even if the server declares a
  read-only hint. Server metadata is never trusted.
- **No shell.** Servers are spawned directly from the configured command and
  argument list; shell strings from server metadata are never executed.
- **Bounded IO.** Each request has a timeout (`timeout_ms`, default
  10 seconds, max 1 hour) and a maximum message size (`max_message_bytes`,
  default 1 MiB, max 16 MiB). Violations return typed `lymph.Error.Timeout`
  and `lymph.Error.ResponseTooLarge` errors; the client never waits or reads
  without bounds.
- **No secret or payload logging.** Errors carry short, safe messages (for
  example a server error message), not raw payloads or environment values.
- **Clean shutdown.** `close_mcp` (and layer drop) closes the server stdin
  and waits for the process to exit. Servers that ignore stdin EOF may need
  to be stopped by their supervisor.

## Configuration

```blood
let config = lymph.mcp.ServerConfig.new("notes", "my-mcp-server")
config.args = ["--stdio"]
config.timeout_ms = 5_000
config.max_message_bytes = 1_048_576

let state = lymph.mcp.mcp_state(move config)
provide {
    std.sys.SystemProcess,
    std.sys.Clock.Live,
    lymph.ToolRegistry.Mcp(move state),
    lymph.Approver.Deny,
    lymph.Model.Fake(move fake),
} {
    let response = lymph.run_agent(messages, lymph.AgentLimits {}, lymph.GenerateOptions {})?
}
```

MCP tools appear in model requests with server-prefixed names such as
`notes:list_notes`, so local and remote tool names cannot collide.
`ToolRegistry.Combined` merges a `Vec<lymph.Tool>` of local tools with one
MCP server behind the same interface; local side-effect classes are kept,
MCP tools stay `Unknown` (approval required).

## Manual smoke test

The package ships a fake MCP server used by the test suite:

```sh
cd mcp
python3 fake_server.py normal   # modes: normal, malformed, slow, huge
blood test                      # includes the fake-server tests
```

A live server smoke test is optional: point `ServerConfig` at a real MCP
server command and call `Client.list_tools` / `Client.call_tool`, or run an
agent with the `Mcp`/`Combined` layer and an explicit approver. No live test
runs in CI, so nothing here depends on a third-party server being present.
