<p>
  <img src="assets/lymph-logo.svg" alt="Lymph logo" width="72" height="72" />
</p>

# Lymph

Lymph is an experimental developer library for building AI agents and LLM
features in [Blood](https://blood-lang.org). It is a framework, not an agent
application: it provides messages, a provider-independent model interface,
typed tools, an agent loop, structured output, an MCP client, a CLI, and
provider packages that applications compose.

> **Experimental.** Lymph is under active design and has no stable API before
> `v0.1`. It is built on Blood, which is itself **pre-alpha**: syntax, the
> standard library, and effects may change without backward compatibility.
> Do not use Lymph in production.

> **Security note.** Blood's cryptography and TLS are early pre-alpha and
> unaudited. Lymph must never send API keys or private data through Blood TLS.
> Providers in this project speak plain HTTP to a local model or to a local
> proxy that terminates TLS. MCP tools are untrusted and require approval by
> default. See [`docs/security-review.md`](docs/security-review.md).

## Why Lymph?

Lymph is named after **lymphocytes**: the white blood cells
that recognize specific threats and coordinate a precise response instead of
acting as one monolithic soldier. A lymphocyte is small, specialized, and
works as part of a system of many cells.

Lymph follows the same idea. It does not ship one opinionated agent with a fixed
prompt and hidden tools. It provides small, typed building blocks — a message,
a model interface, a tool, a bounded loop, a validator — that a developer
assembles into the agent or feature their application needs. Providers, tools,
MCP servers, and the CLI are separate packages, so the core stays small and
independent.

## Status

**v0.1.0 release files (Stage 11)** are prepared — no push, tag, or publish has been performed: the `lymph` core package provides typed
messages, errors, the blocking `Model` service, a scripted test fake,
`generate_text`, typed tools with mandatory side-effect classes, and a
bounded agent loop with fail-closed approval. The
`lymph.provider.openai_compatible` package provides a loopback-only plain HTTP
provider with timeout, response-size, tool-call, and error mapping. Streaming is
intentionally out of scope for `v0.1`; see `docs/streaming.md` for the additive
compatibility boundary. Publishing (push/tag) is a separate maintainer-approved
step that has not been performed.

Core quick example (tested with `Model.Fake` in `core/model_tests.blood`):

```blood
provide { lymph.Model.Fake(move fake) } {
    let response = lymph.generate_text(
        [lymph.Message.user("Hello")],
        lymph.GenerateOptions {},
    )?
    // response.message.content, response.stop_reason, response.usage
}
```

Provider usage and wire mapping are documented in
[`docs/providers.md`](docs/providers.md); the provider is tested against a fake
local HTTP server, so no API key or network is needed for tests.

## Project structure

```text
workspace.blood                  # members, toolchain pin
core/                            # package "lymph": messages, model, tools, agent
providers/openai_compatible/     # the single v0.1 provider
tools/                           # optional concrete tools
mcp/                             # separate MCP client package
cli/                             # separate `lymph` CLI package
examples/                        # quickstart, agent, structured
docs/                            # blood issues, progress, guides
scripts/                         # dependency check and local CI gate
```

## Quick start

Prerequisites: Blood `0.0.22` on `PATH`. Then:

```sh
./scripts/ci.sh   # dependency check + blood check + blood test + docs links
```

The full guide — offline fake-model path, local OpenAI-compatible endpoint
setup, and first request — is in
[`docs/quick-start.md`](docs/quick-start.md). Runnable examples using only
public APIs live in `examples/quickstart` (generate_text), `examples/agent`
(typed tool loop), and `examples/structured` (generate_object); all are
compiled and tested in CI. API details are in
[`docs/api.md`](docs/api.md).

## Provider setup (OpenAI-compatible)

The only `v0.1` provider is `lymph.provider.openai_compatible`. It speaks plain
HTTP/1.1 to a loopback endpoint (`127.0.0.1`, `localhost`, or `[::1]`) and
rejects non-loopback or `https://` URLs because Blood TLS is unaudited; use a
local TLS proxy for a remote API.

```blood
let config = Config.new("http://127.0.0.1:8080/v1", "local-model")
config.api_key = .Some("optional-key")
provide { std.sys.Net.Live, std.sys.Clock.Live, std.sys.Poll.Live } {
    provide { lymph.Model.OpenAICompatible(move config) } {
        let response = lymph.generate_text(
            [lymph.Message.user("Hello")],
            lymph.GenerateOptions { max_output_tokens: .Some(64) },
        )?
    }
}
```

See [`docs/providers.md`](docs/providers.md) for configuration defaults,
timeouts, response-size limits, wire mapping, and the optional live smoke test
(`LYMPH_LIVE_BASE_URL`, `LYMPH_LIVE_MODEL`, `LYMPH_LIVE_API_KEY`).

## Tools

Tools are typed values with a mandatory side-effect class (`Pure`,
`ReadOnly`, `Mutating`, or `Unknown`). Undeclared tools are treated as
side-effecting and require approval. The agent loop (`lymph.run_agent`) is
bounded by `max_steps`, `max_tool_calls`, an output-token cap, and a
wall-clock timeout; tool failures and denied approvals are returned to the
model as error tool results and the loop continues within limits.

```blood
let tools = lymph.tools.default_tools()?
provide {
    lymph.Model.Fake(move fake),
    lymph.ToolRegistry.Simple(move tools),
    lymph.Approver.Deny,
    std.sys.Clock.Live,
} {
    let response = lymph.run_agent(
        [lymph.Message.user("What is 2 + 3?")],
        lymph.AgentLimits {},
        lymph.GenerateOptions {},
    )?
}
```

The optional `lymph.tools` package provides a pure `add` tool, a read-only
`word_count` tool, and `file_read`/`file_write` tools confined to an
explicitly configured workspace directory (`ToolRegistry.Files` layer);
absolute paths, `..` traversal, and symlink escapes outside the workspace
are rejected.

## MCP servers

The separate `lymph.mcp` package spawns MCP servers over stdio and exposes
their tools through the same `ToolRegistry` interface as local tools
(server-prefixed names, `ToolRegistry.Mcp` / `ToolRegistry.Combined`
layers). Every MCP tool is untrusted: side-effecting by default, approval
required, with per-request timeouts and response-size limits. See
[`docs/mcp.md`](docs/mcp.md) for configuration, safety rules, and the fake
server used in tests.

## CLI commands

The separate `lymph.cli` package wraps existing Blood commands (verified
against Blood 0.0.22) instead of reimplementing them:

```sh
lymph dev        # runs `blood run` (there is no `blood dev` verb)
lymph add NAME   # runs `blood pkg add` for a built-in library
lymph test       # runs `blood test`
```

Exit codes and output pass through faithfully. See
[`docs/cli.md`](docs/cli.md) for the catalog (`core`, `provider-openai`,
`tools`, `mcp`), environment overrides (`LYMPH_BLOOD_PATH`, `LYMPH_HOME`),
and exit-code behavior.

## Running tests

Blood `0.0.22` is the pinned target toolchain. Once Blood is on `PATH`:

```sh
scripts/check-deps.sh
blood check
blood test
```

A reproducible local gate is `./scripts/ci.sh`. GitHub Actions runs the same
commands in `.github/workflows/ci.yml`. Provider tests use a fake local HTTP
server and need no API key; the optional live smoke test is configured with
`LYMPH_LIVE_BASE_URL`, `LYMPH_LIVE_MODEL`, and `LYMPH_LIVE_API_KEY`.

## Safety notes

- Non-loopback plain-HTTP URLs are rejected by the provider.
- Never send API keys or private data through Blood TLS.
- Tools require an explicit side-effect class; undeclared tools are treated as
  side-effecting and require approval.
- MCP tools are untrusted, side-effecting by default, and bounded by timeouts
  and response-size limits.
- The CLI wraps existing `blood` commands and never modifies the core.
- File tools are confined to a configured workspace directory; see
  [`docs/security-review.md`](docs/security-review.md) for the full review
  and [`docs/performance.md`](docs/performance.md) for the Stage 9 baseline.

See [`docs/quick-start.md`](docs/quick-start.md) to get started and
[`docs/api.md`](docs/api.md) for the full API reference.

## License

MIT — see [`LICENSE`](LICENSE). Release notes are in
[`CHANGELOG.md`](CHANGELOG.md); contributions in
[`CONTRIBUTING.md`](CONTRIBUTING.md); security policy in
[`SECURITY.md`](SECURITY.md).
