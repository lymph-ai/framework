# Performance baseline (Stage 9)

Recorded on the development machine below with Blood `0.0.22`. Numbers are
a baseline for future comparison only — they include Blood test-harness
startup and compilation, are from a single run, and are not a regression
gate (the bench tests assert only completion under a generous bound).

## Environment

- Linux x86_64 (kernel 7.0.0-48-generic, Ubuntu), 4 cores
- Blood `0.0.22`

## Commands and results

```sh
cd core
blood test 'bench message encode decode round trips'   # 1.37 s wall
blood test 'bench schema generation'                    # 1.12 s wall
blood test 'bench fake agent loop iterations'           # 1.60 s wall
```

Loop counts inside each bench test (`core/bench_tests.blood`):

| Benchmark | Work per run | In-test bound asserted |
|---|---|---|
| Message encode/decode | 1000 × JSON round-trip of a 5-message conversation (incl. tool call/result) | elapsed < 30 s |
| Schema generation | 1000 × `tool_parameters_json` over 4 fields | elapsed < 30 s |
| Fake agent loop | 100 × full agent runs (2 model calls + 1 tool call each) via `Model.Fake` | elapsed < 30 s |

Most of the wall time above is harness startup/compile; the loops
themselves are sub-second on this machine. Re-run the commands after
toolchain or core changes and compare like-for-like.

## Memory and allocation notes

- Message/schema helpers clone where Blood ownership requires it (tool
  specs and history are cloned per model call in the agent loop); no
  attempt is made to micro-optimize allocations in `v0.1` beyond avoiding
  clones in hot provider parsing paths (view-based JSON access).
- Response and message size bounds (provider `max_response_bytes`, MCP
  `max_message_bytes`, file-read 1 MiB cap) also bound allocation from
  untrusted input.
