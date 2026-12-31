# Security policy

Lymph is experimental software built on Blood, which is itself pre-alpha.
Do not use Lymph in production, and do not expose it to untrusted input
without your own additional controls.

## Supported versions

Only the latest `0.1.x` release line receives security fixes. There is no
support promise for older tags.

## Hard rules (by design — please do not weaken them)

- **Never send secrets through Blood TLS.** Blood's cryptography and TLS
  are early pre-alpha and unaudited. The Lymph provider speaks plain HTTP
  to loopback endpoints (`127.0.0.1`, `localhost`, `[::1]`) only and
  rejects non-loopback or `https://` URLs. For a remote API, terminate TLS
  in a local proxy you trust and point Lymph at the proxy.
- **Tool safety is fail-closed.** Every tool declares a side-effect class;
  undeclared or unrecognized tools are treated as side-effecting and
  require approval. MCP tools are always treated this way, whatever the
  server declares.
- **Bounds everywhere.** Agent steps/tool calls/tokens/time, provider
  timeouts and response sizes, MCP timeouts and message sizes, and file
  read caps are all finite by default.
- **Errors must not leak secrets.** Lymph errors and hints never contain
  API keys, authorization headers, or raw provider/server payloads. Treat
  third-party server *content* (including MCP tool results) as untrusted
  model-visible text.

## Reporting a vulnerability

Please report suspected vulnerabilities privately to the maintainers
through a non-public channel (for example a private security advisory on
the hosting repository, once public) rather than a public issue. Include
a minimal reproduction, affected version, and impact. Maintainers will
acknowledge receipt, investigate, and coordinate a fix and disclosure
timeline with you. There is no bug bounty programme.

## Handling secrets in your own applications

- Keep API keys in environment variables or a secret store; never commit
  them or pass them through model-visible tool arguments.
- Give MCP servers only the environment they strictly need; the client
  spawns them directly (never through a shell) with explicit arguments.
- Review tool side-effect classes before approving; `Approver.AllowAll`
  is an explicit opt-in for trusted local setups only.
