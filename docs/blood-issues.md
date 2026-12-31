# Blood Issues and Toolchain Notes

This file records compiler/toolchain gaps, diagnoses, and workarounds found while
building Lymph on Blood `0.0.22`.

## `http` package fetch timeout (Stage 1)

**Observed:** Running `blood pkg add http --dry-run` or `blood pkg add http` from a
member package hung with no output until an external 45-second timeout killed it
(exit 124). The temporary git mirror directory under `~/.cache/blood/pkgs/git`
was created but remained empty.

**Diagnosis:**
- Network access to GitHub works: `git ls-remote https://github.com/anomalyco/blood.git HEAD`
  succeeds, and the pinned package manifest is reachable at the `v0.0.22` tag.
- The hang is in Blood's package fetch path, not in DNS/TLS connectivity: the
  command waits without progress or diagnostics while preparing the mirror.
- No cached `http` package was available locally (`~/.cache/blood/pkgs/git` had
  no completed mirror).

**Options reported to the maintainer:**
1. Official `http` package once its fetch path can be made to complete (warmed
   cache, mirror, or a network fix).
2. A pinned/vendored local dependency.
3. A minimal localhost-only HTTP/1.1 transport on `std.sys.Net` from the
   standard library.

**Decision (approved):** Use the official `http` package if it can be fetched
and used after diagnosis. Otherwise implement the minimal localhost-only HTTP/1.1
transport on the standard library and record why here.

**Outcome:** The official `http` package could not be fetched reliably with the
pinned toolchain after repeated attempts (including `--dry-run`), so `v0.1` uses
the third option: a small localhost-only HTTP/1.1 client in the
`lymph.provider.openai_compatible` package built on `std.sys.Net`. It only dials
loopback addresses and is tested against a fake local HTTP server.

## Known compiler gaps

Additional compile/test issues and minimal reproductions are appended here as
each stage is implemented.

### Layer captures and `provide` in tests (Stage 2)

`pub layer Model.Fake(...)` cannot build linearly owned captured state (for
example `std.sync.Shared` or `Vec`) inline inside the layer body; the compiler
rejected those forms with `unsupported construct: layer_step`. Passing a
pre-built `std.sync.Shared<std.sync.Mutex<State>>` into the layer as a `move`
parameter works and is used for the test fake model. The service itself can use
`fails { Error }`; a layer implementing a service method must declare the same
failure set (implementing an infallible service method with
`fails { std.sys.IoError }` is rejected as a type mismatch).

### Optional fields and no-import namespaces (Stage 2)

`@derive(std.Json)` handles `Option<str>` fields with `null` and default struct
fields when the key is omitted. `std.Show` on enums prints the qualified variant
name (`"Role.System"`), so tests should match variants rather than compare
display strings. Struct fields that are moved into a constructed value require
`move` parameters at the constructor boundary to satisfy Blood's ownership
checker.

### Polling without `std.os.Libc` (Stage 3)

Using `std.os.Libc.poll` directly requires an `ffi` manifest block or a
dependency with `allow_ffi: true`; a regular library layer cannot provide
`std.os.Libc` and is rejected with `service_wiring`/`.Ffi`. The provider uses
the `std.sys.Poll` service instead (`Poll.open`, `Poll.register_fd`,
`Poll.wait`, `Poll.close`) with the existing `.Net`/`.Clock` capabilities.
`std.sys.Token` is constructed as `std.sys.Token { raw: 1 }`; `Token.of` is not
available for arbitrary integers.

### `match try` syntax and string views (Stage 3)

`let x = match try { ... } catch { ... }` is rejected; write
`let x = try { ... } catch { ... }`. Slicing a borrowed `str` returns a view
that cannot be stored in a returned struct or used after a mutation, so the
provider clones slices that become owned `str` values (URLs, HTTP head/body,
parsed response text). `std.buf.push` and other `mut` arguments must be written
`push(mut buf, ...)` at the call site. Tests that spawn a fake server with
`fork` need `.Scheduler` in `test_caps` and must join the task on every exit
path; avoid `?` inside the client `provide` block so a failing call cannot
return before the server task is consumed.

### Heterogeneous typed tools spike (Stage 4)

Probed on Blood `0.0.22` before fixing the tool/agent API:

- Blood has **no trait objects** (`dyn Tool` is rejected with
  `unsupported_type`) and **closures are second-class** (they cannot be
  stored in a struct field). A generic typed handler therefore cannot be
  erased by capturing it in a closure.
- What works: a struct holding a **function pointer**
  (`call: fn(str) -> Result<str, Error>`) plus generic helpers
  `decode_args<T: std.Json>` / `encode_result<T: std.Json>`. Each typed
  tool is a named handler that decodes its concrete argument type, runs
  typed logic, and encodes its concrete result type.
- Dynamic dispatch goes through a **service + layers**: the core
  `ToolRegistry` service (`specs`, `side_effect`, `call`) with a
  `ToolRegistry.Simple` layer over `Vec<Tool>`. The same service is what
  the MCP package bridges remote tools through, so local and MCP tools
  share one interface in the agent loop.
- Calling a stored function pointer borrowed from a `Vec` view needs care:
  extract the pointer into a local, call it with a cloned argument, and
  clone the result parts before returning, otherwise the checker reports
  `view_escapes`. The service op declares `from {}` so its `Result` owns
  what it returns.
- Schemas: Blood 0.0.22 exposes no user-facing derive that introspects an
  arbitrary struct into a JSON schema (`std.meta` derive plans are for
  std traits). `ToolArgs` is therefore a manual trait returning
  `FieldSchema` values, validated by `tool_parameters_json` (supported
  JSON types only, duplicate/empty names and invalid defaults refused).

The spike is kept as a regression test: `core/agent_tests.blood`
("spike heterogeneous typed tools run in one agent") registers `add`
(`AddArgs -> NumResult`) and `shout` (`ShoutArgs -> str`) in one Agent.

### `std.sys.Clock.now()` is nanoseconds (Stage 5)

`Clock.now()` returns nanoseconds, not milliseconds. The MCP client's first
version treated deadlines as milliseconds, which made multi-chunk responses
time out immediately while single-chunk responses happened to pass. Fixed by
converting `timeout_ms` to nanoseconds at deadline construction (and the
same fix in the agent loop). `std.time.Timer.elapsed_ms()` remains the
millisecond API used by the provider transport.

### Subprocess stdio spike (Stage 5)

Probed and kept as a regression test (`cat` echo and the fake MCP server):
Blood can run a subprocess and exchange messages over stdio on `0.0.22`
using `std.sys.spawn_io` with `std.sys.SpawnOptions.piped()` and
`std.sys.IoChild` (`write_all`, `read_stdout_within`, `close_stdin`,
`close_exit`). Two ownership findings shaped the client API:

- `IoChild` is linear, so `Client` operations move the client in and return
  `(Client, Result)` pairs instead of taking `mut` references; the child is
  taken out with `std.mem.replace`, used, and rebuilt into the client.
- A `Shared<Mutex<McpState>>` whose payload owns a linear client cannot be
  cloned or dropped implicitly: the registry layers register a `defer`
  cleanup step calling `Shared.release_mutex_with` so the client is closed
  (stdin closed, process waited) when the provide block exits.

### Fresh-project findings (Stage 10)

- `std.os.args()` excludes the program name. The first CLI binary build
  shifted every command (`help` fell into the usage path); fixed by
  indexing arguments from `0` and verified with the built binary
  (help → 0, unknown → 2, missing Blood → 127).
- Capability grants are strict: depending on `lymph` requires
  `caps: [.Clock]` in the `Dep`, and each package's own `caps` ceiling must
  cover what it grants downstream (providers/tools/mcp/cli). Documented in
  `docs/quick-start.md` after the fresh-project walkthrough hit this.
- `blood pkg add` requires a clean relative path inside a workspace
  (`--path` with absolute/`..` paths is refused); `lymph add` therefore
  documents the workspace-member layout.
