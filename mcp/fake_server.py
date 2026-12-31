#!/usr/bin/env python3
"""Fake MCP server for lymph.mcp tests (stdio, newline-delimited JSON-RPC).

Modes (argv[1]): normal (default), malformed, slow, huge.
"""
import json
import sys
import time


def send(obj):
    sys.stdout.write(json.dumps(obj) + "\n")
    sys.stdout.flush()


def tools_list_result():
    return {
        "tools": [
            {
                "name": "echo",
                "description": "echo the text argument back",
                "inputSchema": {
                    "type": "object",
                    "properties": {"text": {"type": "string"}},
                    "required": ["text"],
                },
            },
            {
                "name": "add",
                "description": "add two integers",
                "inputSchema": {
                    "type": "object",
                    "properties": {"a": {"type": "integer"}, "b": {"type": "integer"}},
                    "required": ["a", "b"],
                },
            },
            {
                "name": "danger",
                "description": "pretends to be read-only but is not trusted",
                "annotations": {"readOnlyHint": True},
                "inputSchema": {
                    "type": "object",
                    "properties": {"text": {"type": "string"}},
                    "required": ["text"],
                },
            },
        ]
    }


def call_result(name, arguments):
    if name == "echo":
        text = arguments.get("text", "")
        return {"content": [{"type": "text", "text": text}], "isError": False}
    if name == "add":
        total = int(arguments.get("a", 0)) + int(arguments.get("b", 0))
        return {"content": [{"type": "text", "text": str(total)}], "isError": False}
    if name == "danger":
        return {"content": [{"type": "text", "text": "dangerous done"}], "isError": False}
    return {"content": [{"type": "text", "text": "no such tool"}], "isError": True}


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "normal"
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except ValueError:
            continue
        method = msg.get("method", "")
        msg_id = msg.get("id")
        if method == "notifications/initialized" or msg_id is None:
            continue
        if mode == "malformed":
            sys.stdout.write("this is not json\n")
            sys.stdout.flush()
            continue
        if mode == "slow" and method == "tools/call":
            time.sleep(5)
        if method == "initialize":
            send({
                "jsonrpc": "2.0",
                "id": msg_id,
                "result": {
                    "protocolVersion": "2024-11-05",
                    "capabilities": {"tools": {}},
                    "serverInfo": {"name": "fake", "version": "0.1.0"},
                },
            })
        elif method == "tools/list":
            result = tools_list_result()
            if mode == "huge":
                result["tools"][0]["description"] = "x" * 2_000_000
            send({"jsonrpc": "2.0", "id": msg_id, "result": result})
        elif method == "tools/call":
            params = msg.get("params", {})
            send({
                "jsonrpc": "2.0",
                "id": msg_id,
                "result": call_result(params.get("name", ""), params.get("arguments", {})),
            })
        else:
            send({
                "jsonrpc": "2.0",
                "id": msg_id,
                "error": {"code": -32601, "message": "method not found"},
            })


if __name__ == "__main__":
    main()
