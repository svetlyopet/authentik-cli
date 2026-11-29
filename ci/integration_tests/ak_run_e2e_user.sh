#!/usr/bin/env bash
# e2e tests for users. Run on its own or through ak_run_e2e.sh.

set -o pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/suite.sh"

TEST_TENANT_NAME="e2e-user-tenant"
TEST_USER_NAME="e2e-user"

create_admin_user_for_tenant() {
  local test_name="Create admin user for tenant"
  test_start "$test_name"
  defer_delete user "$TEST_USER_NAME"
  ak create user "$TEST_USER_NAME" \
    --name="$TEST_USER_NAME" \
    --email="$TEST_USER_NAME@example.com" \
    --tenant-admin="$TEST_TENANT_NAME"
  test_result "$test_name" $?
}

update_user() {
  local test_name="Update user"
  test_start "$test_name"
  ak update user "$TEST_USER_NAME" \
    --email="$TEST_USER_NAME-updated@example.com" \
    --active=false
  test_result "$test_name" $?

  assert_output_contains "Update user keeps unchanged attributes" \
    "\"name\": \"$TEST_USER_NAME\"" get user "$TEST_USER_NAME"
}

delete_user() {
  local test_name="Delete user"
  test_start "$test_name"
  ak delete user "$TEST_USER_NAME"
  test_result "$test_name" $?
}

run_suite() {
  # --tenant-admin adds the user to the tenant's admin group, so the tenant
  # has to exist first.
  fixture_tenant "$TEST_TENANT_NAME"

  create_admin_user_for_tenant
  update_user
  delete_user
}

e2e_suite_main
