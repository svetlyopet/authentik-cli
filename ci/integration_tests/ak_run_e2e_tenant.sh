#!/usr/bin/env bash
# e2e tests for tenants. Run on its own or through ak_run_e2e.sh.

set -o pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/suite.sh"

TEST_TENANT_NAME="e2e-tenant"

create_tenant() {
  local test_name="Create tenant"
  test_start "$test_name"
  defer_delete tenant "$TEST_TENANT_NAME"
  ak create tenant "$TEST_TENANT_NAME"
  test_result "$test_name" $?
}

delete_tenant() {
  local test_name="Delete tenant"
  test_start "$test_name"
  ak delete tenant "$TEST_TENANT_NAME"
  test_result "$test_name" $?
}

run_suite() {
  create_tenant
  delete_tenant
}

e2e_suite_main
