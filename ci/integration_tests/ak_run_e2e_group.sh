#!/usr/bin/env bash
# e2e tests for groups. Run on its own or through ak_run_e2e.sh.

set -o pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/suite.sh"

TEST_GROUP_NAME="e2e-group"
TEST_GROUP_RENAMED="e2e-group-renamed"

create_group() {
  local test_name="Create group"
  test_start "$test_name"
  defer_delete group "$TEST_GROUP_NAME"
  ak create group "$TEST_GROUP_NAME"
  test_result "$test_name" $?
}

update_group() {
  local test_name="Update group"
  test_start "$test_name"
  defer_delete group "$TEST_GROUP_RENAMED"
  ak update group "$TEST_GROUP_NAME" --name="$TEST_GROUP_RENAMED"
  test_result "$test_name" $?
}

delete_group() {
  local test_name="Delete group"
  test_start "$test_name"
  ak delete group "$TEST_GROUP_RENAMED"
  test_result "$test_name" $?
}

run_suite() {
  create_group
  update_group
  delete_group
}

e2e_suite_main
