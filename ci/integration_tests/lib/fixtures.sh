# Fixtures and cleanup for the e2e suites. Sourced, never executed.
#
# A fixture creates an object a suite needs but does not test, e.g. the tenant
# a tenant-admin user belongs to. Fixtures are setup, not tests: they print no
# PASSED/FAILED, and if one fails the suite stops.
#
# Every object a suite creates, fixture or object under test, is registered with
# defer_delete. When the suite exits, passed or failed, the objects that still
# exist are deleted, newest first, so a user goes before the tenant it is in.

[[ -n "${_AK_E2E_FIXTURES_LOADED:-}" ]] && return 0
_AK_E2E_FIXTURES_LOADED=1

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

_AK_E2E_CLEANUP=()

# defer_delete <kind> <name>: delete the object when the suite exits, if it
# still exists then. Tests that delete their object leave nothing to do.
defer_delete() {
  _AK_E2E_CLEANUP+=("$1"$'\t'"$2")
}

run_cleanup() {
  local i kind name
  for ((i = ${#_AK_E2E_CLEANUP[@]} - 1; i >= 0; i--)); do
    IFS=$'\t' read -r kind name <<<"${_AK_E2E_CLEANUP[i]}"
    if ak get "$kind" "$name" &>/dev/null; then
      if ak delete "$kind" "$name" &>/dev/null; then
        echo "Cleanup: deleted $kind $name"
      else
        echo -e "${YELLOW}Cleanup: could not delete $kind $name${ENDCOLOR}"
      fi
    fi
  done
  _AK_E2E_CLEANUP=()
}

fixture_failed() {
  echo -e "${RED}Fixture $1 FAILED${ENDCOLOR}\n"
  exit 1
}

fixture_tenant() {
  echo "Fixture: tenant $1"
  defer_delete tenant "$1"
  ak create tenant "$1" >/dev/null || fixture_failed "tenant $1"
}
