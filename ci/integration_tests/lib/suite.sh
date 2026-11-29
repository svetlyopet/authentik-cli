# Entry point for an ak_run_e2e_<object>.sh suite. Sourced, never executed.
#
# A suite sources this file, defines run_suite and ends with e2e_suite_main.
# Started by ak_run_e2e.sh it reuses the runner's setup; run on its own it
# does the setup itself.

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
source "$(dirname "${BASH_SOURCE[0]}")/setup.sh"
source "$(dirname "${BASH_SOURCE[0]}")/fixtures.sh"

_e2e_suite_exit() {
  local rc=$?
  run_cleanup
  e2e_teardown
  exit $rc
}

e2e_suite_main() {
  trap _e2e_suite_exit EXIT
  if [[ -z "${AK_E2E_SETUP_DONE:-}" ]]; then
    e2e_setup
  fi
  run_suite
}
