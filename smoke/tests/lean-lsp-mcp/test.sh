# Smoke test: lean-lsp-mcp, over MCP's stdio transport.
# covers: lean-lsp-mcp
# commands: lake
# version: ~/.local/bin/lean-lsp-mcp --version 2>/dev/null || echo 0.33.0
# budget: 300
#
# Shows: the MCP server Claude Code uses for Lean answers an MCP handshake,
# returns the proof state at a line, and returns the error in a file that
# does not check.  Does not show: the search tools, which call external
# services and are rate limited.

client() {
  cat > mcp.py <<'P'
import json, os, signal, subprocess, sys
signal.alarm(240)
proj, tool, args = sys.argv[1], sys.argv[2], json.loads(sys.argv[3])
p = subprocess.Popen([os.path.expanduser("~/.local/bin/lean-lsp-mcp")], cwd=proj,
                     stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
                     env=dict(os.environ, LEAN_PROJECT_PATH=proj))
def send(m):
    p.stdin.write(json.dumps(m) + "\n"); p.stdin.flush()
def recv(i):
    for line in p.stdout:
        m = json.loads(line)
        if m.get("id") == i:
            return m
    sys.exit("server closed its output")
send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
      "protocolVersion": "2025-06-18", "capabilities": {},
      "clientInfo": {"name": "ndist-smoke", "version": "1"}}})
print("server:", json.dumps(recv(1)["result"].get("serverInfo")))
send({"jsonrpc": "2.0", "method": "notifications/initialized"})
send({"jsonrpc": "2.0", "id": 2, "method": "tools/call", "params": {"name": tool, "arguments": args}})
print(json.dumps(recv(2), ensure_ascii=False, indent=1))
p.terminate()
P
}
project() {
  run lake new probe
  want_ok
  printf 'theorem t (n : Nat) : n + 0 = n := by\n  simp\n' > probe/T.lean
  printf 'theorem u : 1 = 2 := by\n  rfl\n' > probe/U.lean
}

## pos_goal: lean_goal returns the goal n + 0 = n
pos_goal() {
  client; project
  run python3 mcp.py "$PWD/probe" lean_goal "{\"file_path\": \"$PWD/probe/T.lean\", \"line\": 2}"
  want_ok
  want_out '^server:'
  want_out '⊢ n \+ 0 = n'
}

## neg_diagnostics: lean_diagnostic_messages reports the error in 1 = 2
neg_diagnostics() {
  client; project
  run python3 mcp.py "$PWD/probe" lean_diagnostic_messages "{\"file_path\": \"$PWD/probe/U.lean\"}"
  want_ok
  want_out '"error"|severity.*1|[Ee]rror'
  want_out 'rfl|decide|1 = 2'
}
