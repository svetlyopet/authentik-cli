#!/usr/bin/env bash
# Derives authentik-cli release versions from the Authentik SDK pinned in go.mod.
#
# The SDK (goauthentik.io/api/v3) is versioned v3.YYYYMM0.P for Authentik YYYY.M.P.
# CLI releases are tagged v<authentik>-<N>, N starting at 1 per Authentik version.
#
# Usage: scripts/version.sh <command>
#   sdk            print the pinned SDK version, e.g. v3.2026080.5
#   authentik      print the Authentik version, e.g. 2026.8.5
#   next           print the next release version, e.g. 2026.8.5-3 (needs git tags)
#   verify         exit 0 only if Authentik released the derived version
#   changed <rev>  exit 0 if the SDK in <rev>:go.mod differs from the current one;
#                  if <rev> is unreadable, exit 0 only when no release tag exists yet;
#                  always exit 1 if HEAD is already tagged as a release
#
# Environment:
#   GO_MOD        path to go.mod (default: go.mod next to this script's parent dir)
#   AK_TAGS_URL   base URL for Authentik tag lookups
#   AK_CURL_RETRIES  retries for transient lookup failures (default 3)
#   GITHUB_TOKEN  optional, used for GitHub API requests
set -euo pipefail

SDK_MODULE="goauthentik.io/api/v3"
GO_MOD="${GO_MOD:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/go.mod}"
AK_TAGS_URL="${AK_TAGS_URL:-https://api.github.com/repos/goauthentik/authentik/git/ref/tags/version}"

die() {
  echo "version.sh: $*" >&2
  exit 1
}

# sdk_from_stdin: prints the SDK version required by the go.mod read from stdin.
sdk_from_stdin() {
  awk -v mod="$SDK_MODULE" '
    $1 == mod { print $2; exit }
    $1 == "require" && $2 == mod { print $3; exit }
  '
}

sdk_version() {
  [ -f "$GO_MOD" ] || die "go.mod not found at $GO_MOD"
  local sdk
  sdk="$(sdk_from_stdin <"$GO_MOD")"
  [ -n "$sdk" ] || die "$SDK_MODULE is not required in $GO_MOD"
  echo "$sdk"
}

# to_authentik <sdk>: maps v3.YYYYMM0.P to YYYY.M.P, rejecting anything else.
to_authentik() {
  local sdk="$1"
  if [[ ! "$sdk" =~ ^v3\.([0-9]{4})([0-9]{2})0\.([0-9]+)$ ]]; then
    die "unsupported $SDK_MODULE version '$sdk' (expected v3.YYYYMM0.P, no pre-releases)"
  fi
  local year="${BASH_REMATCH[1]}" month=$((10#${BASH_REMATCH[2]})) patch=$((10#${BASH_REMATCH[3]}))
  if [ "$month" -lt 1 ] || [ "$month" -gt 12 ]; then
    die "unsupported $SDK_MODULE version '$sdk' (month $month out of range)"
  fi
  echo "$year.$month.$patch"
}

authentik_version() {
  local sdk
  sdk="$(sdk_version)"
  to_authentik "$sdk"
}

# release_numbers <authentik>: prints N for every tag v<authentik>-<N>.
release_numbers() {
  local pattern="^v${1//./\\.}-([1-9][0-9]*)$" tag
  while IFS= read -r tag; do
    if [[ "$tag" =~ $pattern ]]; then
      echo "${BASH_REMATCH[1]}"
    fi
  done < <(git tag -l "v$1-*")
}

cmd_next() {
  local ak max
  ak="$(authentik_version)"
  max="$(release_numbers "$ak" | sort -n | tail -n 1)"
  echo "$ak-$((${max:-0} + 1))"
}

cmd_verify() {
  local sdk ak code rc=0
  sdk="$(sdk_version)"
  ak="$(to_authentik "$sdk")"
  local args=(-sSL -f -o /dev/null -w '%{http_code}' --retry "${AK_CURL_RETRIES:-3}")
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    args+=(-H "Authorization: Bearer $GITHUB_TOKEN")
  fi
  code="$(curl "${args[@]}" "$AK_TAGS_URL/$ak" 2>/dev/null)" || rc=$?
  if [ "$rc" -eq 0 ]; then
    echo "Authentik $ak is released ($SDK_MODULE $sdk)"
    return
  fi
  # 404 from the GitHub API, or curl exit 37 (file not found) for file:// lookups.
  if [ "$code" = "404" ] || [ "$rc" -eq 37 ]; then
    die "$SDK_MODULE $sdk maps to Authentik $ak, but Authentik has no release version/$ak"
  fi
  die "could not check whether Authentik $ak is released (HTTP $code, curl exit $rc); retry later"
}

cmd_changed() {
  local rev="${1:-}" current previous
  [ -n "$rev" ] || die "usage: version.sh changed <rev>"
  current="$(sdk_version)"
  # A re-run of an already released commit must not release it again.
  local ak tag
  ak="$(to_authentik "$current")"
  while IFS= read -r tag; do
    if [[ "$tag" =~ ^v${ak//./\\.}-[1-9][0-9]*$ ]]; then
      return 1
    fi
  done < <(git tag --points-at HEAD 2>/dev/null)
  if previous="$(git show "$rev:go.mod" 2>/dev/null | sdk_from_stdin)" && git cat-file -e "$rev^{commit}" 2>/dev/null; then
    [ "$previous" != "$current" ]
    return
  fi
  # Unknown revision (e.g. first push or force push): only release if this
  # Authentik version has never been released.
  [ -z "$(release_numbers "$ak")" ]
}

case "${1:-}" in
  sdk) sdk_version ;;
  authentik) authentik_version ;;
  next) cmd_next ;;
  verify) cmd_verify ;;
  changed) shift; cmd_changed "$@" ;;
  *)
    awk 'NR > 1 && /^set -euo/ { exit } NR > 1 && /^#/ { sub(/^# ?/, ""); print }' "${BASH_SOURCE[0]}" >&2
    exit 2
    ;;
esac
