#!/usr/bin/env bash
# Runs the e2e suites against the Authentik started by ak_bootstrap.sh.
#
#   ak_run_e2e.sh              run every ak_run_e2e_<suite>.sh in this directory
#   ak_run_e2e.sh user app     run only the named suites
#
# The setup (Authentik health, default flows, CLI build, config) runs once. Each
# suite then runs in its own process: a failing test stops its suite, the other
# suites still run, and the exit code is non-zero if any suite failed.

set -o pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/setup.sh"

usage() {
  echo "Usage: $0 [suite...]"
  echo "Suites: $(list_suites | tr '\n' ' ')"
}

list_suites() {
  local file
  for file in "$CI_TEST_DIR"/ak_run_e2e_*.sh; do
    file=$(basename "$file" .sh)
    echo "${file#ak_run_e2e_}"
  done
}

main() {
  local suites=() suite
  local passed=() failed=()

  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 0
  fi

  if [[ $# -gt 0 ]]; then
    suites=("$@")
  else
    mapfile -t suites < <(list_suites)
  fi

  for suite in "${suites[@]}"; do
    if [[ ! -f "$CI_TEST_DIR/ak_run_e2e_$suite.sh" ]]; then
      echo -e "${RED}Unknown suite: $suite${ENDCOLOR}"
      usage
      exit 1
    fi
  done

  trap e2e_teardown EXIT
  e2e_setup

  for suite in "${suites[@]}"; do
    echo -e "${YELLOW}=== Suite: $suite ===${ENDCOLOR}"
    if bash "$CI_TEST_DIR/ak_run_e2e_$suite.sh"; then
      passed+=("$suite")
    else
      failed+=("$suite")
    fi
    echo
  done

  echo "=== Summary ==="
  for suite in "${passed[@]}"; do
    echo -e "$suite ${GREEN}PASSED${ENDCOLOR}"
  done
  for suite in "${failed[@]}"; do
    echo -e "$suite ${RED}FAILED${ENDCOLOR}"
  done
  echo

  [[ ${#failed[@]} -eq 0 ]]
}

main "$@"
