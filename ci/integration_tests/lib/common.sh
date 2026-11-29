# Shared paths, output and assertion helpers for the e2e suites.
# Sourced by ak_run_e2e.sh and every ak_run_e2e_<object>.sh, never executed.

[[ -n "${_AK_E2E_COMMON_LOADED:-}" ]] && return 0
_AK_E2E_COMMON_LOADED=1

YELLOW="\033[33m"
GREEN="\033[32m"
RED="\033[31m"
ENDCOLOR="\033[0m"

# Paths are resolved from this file, so the scripts work from any directory.
CI_TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "$CI_TEST_DIR/../.." && pwd)"
CI_ENV_FILE="$CI_TEST_DIR/.env"
AK_CLI_PATH="$REPO_ROOT/bin"
AK_CLI_BIN="$AK_CLI_PATH/ak"

# Runs the CLI under test. HOME points at the temporary directory created by
# e2e_setup, so the CLI reads and writes its config there and never touches the
# developer's own ~/.authentik-cli.
ak() {
  HOME="${AK_E2E_HOME:?AK_E2E_HOME is not set, run e2e_setup first}" "$AK_CLI_BIN" "$@"
}

test_start() {
  echo "Test case: $1"
}

# test_result <name> <exit code>: a failed test ends the suite, because the
# next tests of a suite build on the objects the earlier ones created.
test_result() {
  if [ "$2" -ne 0 ]; then
    echo -e "$1 ${RED}FAILED${ENDCOLOR}\n"
    exit 1
  fi
  echo -e "$1 ${GREEN}PASSED${ENDCOLOR}\n"
}

# assert_output_contains <name> <fixed string> <ak args...>: runs the CLI and
# passes when its output contains the string.
assert_output_contains() {
  local name="$1" needle="$2"
  shift 2
  test_start "$name"
  ak "$@" | grep -qF -- "$needle"
  test_result "$name" $?
}
