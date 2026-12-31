# Quick start

This guide takes you from a clean checkout to a first response. It assumes
Blood `0.0.22` (the pinned toolchain in `workspace.blood`) is installed and
on `PATH`; check with `blood --help`.

## 1. Get the code and run the tests

```sh
git clone <your-lymph-checkout>
cd Lymph
./scripts/ci.sh   # dependency check + blood check + blood test + docs links
```

The full suite needs no network and no API key: provider and MCP tests run
against fake local servers, and the examples run offline against the
scripted fake model.

## Using Lymph in your own project

Lymph is a Blood workspace, not a registry package: add your app as a
workspace member next to the Lymph packages (for example under
`examples/` in your checkout, which the workspace glob already covers),
or list the Lymph package directories as members of your own workspace.
Path dependencies must be clean relative paths inside the workspace —
that is also what `lymph add <name>` delegates to `blood pkg add`.

A minimal app manifest grants the capabilities each Lymph package needs:

```blood
Package {
    name: "myapp"
    version: "0.1.0"
    entry: "myapp.main"
    deps: [
        Dep { name: "lymph", caps: [.Clock] },
        Dep { name: "lymph.tools", caps: [.Clock, .Fs] },
        Dep { name: "lymph.provider.openai_compatible", caps: [.Clock, .Net] }
    ]
    caps: [.Clock, .Fs, .Net]
    test_caps: [.Clock, .Fs, .Net]
}
```

(Only declare the deps you use; `lymph.mcp` needs `[.Clock, .Process]` and
`lymph.cli` needs `[.Clock, .Env, .Fs, .Process, .Stdio]`.) Your
`namespace myapp` file provides `pub fn main() -> u8`. This layout was
verified end-to-end in the Stage 10 fresh-project walkthrough
(`docs/release-candidate.md`).

## 2. First request (offline, fake model)

The quickstart example is the smallest complete program:

```blood
provide { lymph.Model.Fake(move fake) } {
    let response = lymph.generate_text(
        [lymph.Message.user("Say hello")],
        lymph.GenerateOptions { max_output_tokens: .Some(64) },
    )?
    // response.message.content, response.stop_reason, response.usage
}
```

Run it with `blood test` in `examples/quickstart` (its smoke test executes
the demo), or copy the pattern into your own package. `Model.Fake` is a
scripted stand-in for tests and demos; production code provides the real
provider layer instead (next step). The runnable version lives in
[`examples/quickstart/main.blood`](../examples/quickstart/main.blood).

## 3. First request (local OpenAI-compatible endpoint)

Lymph's only `v0.1` provider speaks plain HTTP to a **loopback**
OpenAI-compatible endpoint (for example a local llama.cpp, vLLM, LM Studio,
or LiteLLM-compatible server) — never to a remote URL, and never through
Blood TLS. Start such a server bound to `127.0.0.1`, then:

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

If your endpoint requires HTTPS, put a TLS-terminating proxy on loopback
and point `base_url` at the proxy. Full configuration, limits, and wire
mapping are in [`providers.md`](providers.md). An optional live smoke test
is available:

```sh
LYMPH_LIVE_BASE_URL=http://127.0.0.1:8080/v1 \
LYMPH_LIVE_MODEL=local-model \
LYMPH_LIVE_API_KEY=optional-key \
blood test
```

## 4. Next steps

- Typed tool agent with approval: `examples/agent` and the Tools section
  of [`api.md`](api.md).
- Structured output: `examples/structured` and
  [`api.md`](api.md#structured-output-generate_objectt).
- MCP servers: [`mcp.md`](mcp.md).
- CLI (`lymph dev` / `lymph test` / `lymph add`): [`cli.md`](cli.md).

## Safety reminders

- Non-loopback or `https://` provider URLs are rejected before connecting.
- Side-effecting tools (including every MCP tool) require approval.
- Never send secrets through Blood TLS; see the Safety notes in
  [`../README.md`](../README.md) (a dedicated `SECURITY.md` ships with the
  public release).
