#!/usr/bin/env bash
# Tests for scripts/version.sh. Run with: bash scripts/version_test.sh
set -uo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/version.sh"
FAILURES=0
TESTS=0
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

pass() { TESTS=$((TESTS + 1)); }
fail() {
  TESTS=$((TESTS + 1))
  FAILURES=$((FAILURES + 1))
  echo "FAIL: $1" >&2
}

# assert_eq <name> <expected> <cmd...>: runs cmd, compares stdout and requires exit 0.
assert_eq() {
  local name="$1" expected="$2"
  shift 2
  local got
  if got="$("$@" 2>/dev/null)" && [ "$got" = "$expected" ]; then
    pass
  else
    fail "$name: expected '$expected', got '$got'"
  fi
}

# assert_ok <name> <cmd...>: requires exit 0.
assert_ok() {
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then pass; else fail "$name: expected success"; fi
}

# assert_fails_with <name> <stderr-substring> <cmd...>: requires a non-zero exit
# and a stderr containing the substring.
assert_fails_with() {
  local name="$1" want="$2" err
  shift 2
  if err="$("$@" 2>&1 >/dev/null)"; then
    fail "$name: expected failure"
  elif [[ "$err" != *"$want"* ]]; then
    fail "$name: expected stderr to contain '$want', got '$err'"
  else
    pass
  fi
}

# assert_fails <name> <cmd...>: requires a non-zero exit.
assert_fails() {
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then fail "$name: expected failure"; else pass; fi
}

# new_repo <sdk-version>: creates a git repo with a go.mod pinning the SDK and cds into it.
new_repo() {
  local dir
  dir="$(mktemp -d "$TMP_ROOT/repo.XXXXXX")"
  cd "$dir" || exit 1
  git init -q
  git config user.email test@example.com
  git config user.name test
  git config commit.gpgSign false
  git config tag.gpgSign false
  write_gomod "$1"
  git add go.mod
  git commit -qm init
}

# write_gomod <sdk-version> [cobra-version]: writes go.mod in the current directory.
write_gomod() {
  cat >go.mod <<EOF
module example.com/test

go 1.27.4

require (
	github.com/spf13/cobra ${2:-v1.10.2}
	goauthentik.io/api/v3 $1
)
EOF
}

# ---- authentik / sdk -------------------------------------------------------

new_repo v3.2026080.5
assert_eq "authentik parses require block" "2026.8.5" env GO_MOD=go.mod "$SCRIPT" authentik
assert_eq "sdk prints raw version" "v3.2026080.5" env GO_MOD=go.mod "$SCRIPT" sdk

write_gomod v3.2026110.12
assert_eq "authentik two-digit month and patch" "2026.11.12" env GO_MOD=go.mod "$SCRIPT" authentik

printf 'module example.com/test\n\ngo 1.27.4\n\nrequire goauthentik.io/api/v3 v3.2025120.3\n' >go.mod
assert_eq "authentik parses single-line require" "2025.12.3" env GO_MOD=go.mod "$SCRIPT" authentik

write_gomod v3.2026110.0-rc2
assert_fails "authentik rejects pre-release SDK" env GO_MOD=go.mod "$SCRIPT" authentik

write_gomod v3.2023104.1
assert_fails "authentik rejects old SDK scheme" env GO_MOD=go.mod "$SCRIPT" authentik

write_gomod v3.2026130.1
assert_fails "authentik rejects month 13" env GO_MOD=go.mod "$SCRIPT" authentik

printf 'module example.com/test\n\ngo 1.27.4\n' >go.mod
assert_fails "authentik fails without SDK" env GO_MOD=go.mod "$SCRIPT" authentik

# ---- next ------------------------------------------------------------------

new_repo v3.2026080.5
assert_eq "next without tags" "2026.8.5-1" env GO_MOD=go.mod "$SCRIPT" next

for t in v2026.8.5-1 v2026.8.5-2 v2026.8.5-10 v2026.8.4-7 v2026.8.50-1 v2026.8.5-rc1 v2026.8.5-01; do
  git tag "$t"
done
assert_eq "next ignores foreign and malformed tags" "2026.8.5-11" env GO_MOD=go.mod "$SCRIPT" next

# ---- verify ----------------------------------------------------------------

new_repo v3.2026080.5
tags_dir="$(mktemp -d "$TMP_ROOT/tags.XXXXXX")"
assert_fails "verify fails when Authentik tag is missing" env GO_MOD=go.mod AK_TAGS_URL="file://$tags_dir" "$SCRIPT" verify
echo '{}' >"$tags_dir/2026.8.5"
assert_ok "verify passes when Authentik tag exists" env GO_MOD=go.mod AK_TAGS_URL="file://$tags_dir" "$SCRIPT" verify
assert_fails_with "verify reports unreachable API as a check failure, not a missing release" \
  "could not check" env GO_MOD=go.mod AK_TAGS_URL="http://127.0.0.1:9" AK_CURL_RETRIES=0 "$SCRIPT" verify

# ---- changed ---------------------------------------------------------------

new_repo v3.2026080.5
write_gomod v3.2026080.6
git commit -qam "bump sdk"
assert_ok "changed after SDK bump" env GO_MOD=go.mod "$SCRIPT" changed HEAD~1
git tag v2026.8.6-1
assert_fails "changed when HEAD is already released (re-run)" env GO_MOD=go.mod "$SCRIPT" changed HEAD~1
git tag -d v2026.8.6-1 >/dev/null

write_gomod v3.2026080.6 v1.10.3
git commit -qam "bump other dep"
assert_fails "changed after unrelated go.mod change" env GO_MOD=go.mod "$SCRIPT" changed HEAD~1

zero=0000000000000000000000000000000000000000
assert_ok "changed with unknown rev and no release tag" env GO_MOD=go.mod "$SCRIPT" changed "$zero"
git tag v2026.8.6-1
assert_fails "changed with unknown rev and existing release tag" env GO_MOD=go.mod "$SCRIPT" changed "$zero"

# ---- usage -----------------------------------------------------------------

assert_fails_with "usage is printed for unknown commands" "Usage: scripts/version.sh <command>" "$SCRIPT" bogus

# ----------------------------------------------------------------------------

echo "$((TESTS - FAILURES))/$TESTS passed"
[ "$FAILURES" -eq 0 ]
