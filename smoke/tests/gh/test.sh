# Smoke test: the GitHub CLI.
# covers: gh
# commands: gh
# version: gh --version
# budget: 60
#
# Shows: gh runs, offline, and holds no GitHub credential, which is how the
# server is meant to be: participants push with keys forwarded from their own
# machines.  Does not show: that gh can reach GitHub.

## func_help: gh runs offline
func_help() {
  run gh help
  want_ok
  want_out 'Work seamlessly with GitHub'
}

## neg_no_credential: gh holds no GitHub credential, by design
neg_no_credential() {
  want "no GH_TOKEN or GITHUB_TOKEN in the environment" test -z "${GH_TOKEN:-}${GITHUB_TOKEN:-}"
  run gh auth status
  want_fail
  want_out 'not logged in'
}
