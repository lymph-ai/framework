# Streaming Compatibility Boundary

**Status:** reviewed in Stage 2 (Core), rechecked in Stage 9 (Hardening).

Streaming is out of scope for Lymph `v0.1`. `lymph.Model` is blocking
request/response only: it has one required method, `generate`, which returns a
complete `Response` or fails with `lymph.Error`. There are no streaming types,
callbacks, event enums, or provider methods in the `v0.1` API.

A later version can add streaming without breaking `v0.1` providers or callers:

1. Add a **separate** optional service (working name `StreamModel`) with its
   own `stream(request)` method and event/handle types. Do not add a method to
   `lymph.Model`; existing provider layers and test fakes keep implementing the
   same `Model` contract unchanged.
2. Keep `Request`, `Response`, `Message`, and `GenerateOptions` as they are, or
   extend them only with defaults that `std.Json` decoding can omit when
   absent. `generate_text` keeps its current signature and blocking behavior.
3. Providers may implement `StreamModel` in addition to `Model`, or a future
   adapter can expose streaming from an existing blocking provider by chunking
   the final `Response`. Callers that want streaming opt into the new service;
   callers that use `Model` are unaffected.
4. Streaming event types can accumulate deltas into the same final `Message`
   and `Usage` shapes, so a streamed call can produce the same `Response`
   contract at completion.

This boundary was confirmed by the Stage 3 provider work: the OpenAI-compatible
provider implements only `Model.generate` and does not depend on streaming
types or provider-specific response chunks.

## Stage 9 re-check

Confirmed against the frozen `v0.1` shapes:

- `Model.generate(request) -> Response` is unchanged since Stage 2; a
  future streaming API can be introduced as a new optional service (for
  example `Model.Stream`) with its own layer implementations, without
  touching existing `Model` implementations.
- `Request` gained only `response_format_json: Option<str> = .None`
  (Stage 7) — additive with a default, so existing struct literals and
  provider mappings keep working.
- `Response`, `Message`, and error shapes needed for streamed chunks
  (content deltas, tool-call fragments) can be added as new types; no
  v0.1 type needs to change shape to carry them later.
