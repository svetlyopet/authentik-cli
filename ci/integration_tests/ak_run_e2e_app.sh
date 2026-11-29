#!/usr/bin/env bash
# e2e tests for applications. Run on its own or through ak_run_e2e.sh.
#
# Apps use Authentik's default flows, which e2e_setup waits for.

set -o pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/suite.sh"

TEST_OIDC_APP_NAME="e2e-app-oidc"

create_app_oidc() {
  local test_name="Create OIDC app"
  test_start "$test_name"
  defer_delete app "$TEST_OIDC_APP_NAME"
  ak create app "$TEST_OIDC_APP_NAME" \
    --provider-type=oidc \
    --oidc-client-type=confidential \
    --oidc-redirect-uri-strict=http://localhost:8000 \
    --oidc-redirect-uri-regex='http://*.local:9000'
  test_result "$test_name" $?
}

update_app_oidc() {
  local test_name="Update OIDC app"
  test_start "$test_name"
  ak update app "$TEST_OIDC_APP_NAME" \
    --oidc-client-type=public \
    --oidc-redirect-uri-strict=http://localhost:8080
  test_result "$test_name" $?

  assert_output_contains "Update OIDC app keeps unchanged redirect URIs" \
    "local:9000" get app "$TEST_OIDC_APP_NAME"
}

delete_app() {
  local test_name="Delete app"
  test_start "$test_name"
  ak delete app "$TEST_OIDC_APP_NAME"
  test_result "$test_name" $?
}

run_suite() {
  create_app_oidc
  update_app_oidc
  delete_app
}

e2e_suite_main
