# Smoke test: Claude Code.
# covers: claude
# commands: claude
# version: claude --version
# budget: 240
# network: host
#
# Shows: Claude Code starts as the shared account, lean-lsp-mcp is registered
# with it and passes Claude Code's health check, and, opt-in, one prompt
# completes against the API.  Does not show: that any model or tool behaves
# well.  Network: the health check and the opt-in prompt may reach the API.
# No case prints or reads the API key.

## func_version: claude reports a version
func_version() {
  run claude --version
  want_ok
  want_out '^[0-9]+\.[0-9]+\.[0-9]+'
}

## func_mcp: lean-lsp-mcp is registered and connects
func_mcp() {
  run claude mcp list
  want_ok
  want_out 'lean-lsp-mcp: .*Connected'
}

## optin_prompt: one prompt completes against the API (spends tokens)
optin_prompt() {
  run claude -p 'Reply with the decimal value of 6 times 7 and nothing else.'
  want_ok
  want_out '^42$'
}
