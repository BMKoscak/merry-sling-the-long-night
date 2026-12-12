"""Call one tool on the MCP-for-Blender server from the command line.

usage: python tools/mcp_call.py <tool> [json-args | @file.py-for-execute_blender_code] [--port 9877] [--out img.png]
Images returned by the tool (e.g. `look`) are saved to --out.
"""
import base64, json, os, subprocess, sys

EXE = os.path.expanduser(r"~\.local\share\blender-mcp\Scripts\mcp-for-blender.exe")


def main() -> None:
    a = sys.argv[1:]
    port, out = "9877", None
    if "--port" in a:
        i = a.index("--port"); port = a[i + 1]; del a[i:i + 2]
    if "--out" in a:
        i = a.index("--out"); out = a[i + 1]; del a[i:i + 2]
    tool = a[0]
    args = {}
    if len(a) > 1:
        args = {"code": open(a[1][1:], encoding="utf-8").read()} if a[1].startswith("@") else json.loads(a[1])
    env = dict(os.environ, BLENDER_PORT=port, PYTHONIOENCODING="utf-8")
    p = subprocess.Popen([EXE], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=env, text=True, encoding="utf-8")

    def send(m):
        p.stdin.write(json.dumps(m) + "\n"); p.stdin.flush()

    send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2024-11-05", "capabilities": {}, "clientInfo": {"name": "cli", "version": "1"}}})
    p.stdout.readline()
    send({"jsonrpc": "2.0", "method": "notifications/initialized"})
    send({"jsonrpc": "2.0", "id": 2, "method": "tools/call", "params": {"name": tool, "arguments": args}})
    for line in p.stdout:
        d = json.loads(line)
        if d.get("id") != 2:
            continue
        for c in d.get("result", {}).get("content", []):
            if c["type"] == "text":
                print(c["text"])
            elif c["type"] == "image" and out:
                open(out, "wb").write(base64.b64decode(c["data"])); print("saved", out)
        if "error" in d:
            print("ERROR", d["error"])
        break
    p.stdin.close(); p.terminate()


if __name__ == "__main__":
    main()
