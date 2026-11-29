# Environment setup shared by all e2e suites: wait for Authentik, build the CLI
# and write its config. Sourced, never executed.
#
# The runner calls e2e_setup once and exports AK_E2E_SETUP_DONE, so the suites
# it starts skip it. A suite run on its own calls it itself.

[[ -n "${_AK_E2E_SETUP_LOADED:-}" ]] && return 0
_AK_E2E_SETUP_LOADED=1

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

# Set only in the process that ran e2e_setup, so only that process tears down.
_AK_E2E_OWNS_SETUP=""

load_env() {
  if [ ! -f "$CI_ENV_FILE" ]; then
    echo -e "${RED}$CI_ENV_FILE not found.${ENDCOLOR} Start Authentik first: ci/integration_tests/ak_bootstrap.sh create"
    exit 1
  fi
  source "$CI_ENV_FILE"
}

# How long to wait, in seconds, for Authentik to become usable: healthy and with
# its default flows applied. On a fresh database Authentik first runs all its
# migrations, which can take several minutes on a slow machine.
: "${AK_E2E_WAIT_TIMEOUT:=600}"
AK_E2E_WAIT_INTERVAL=5
AK_E2E_WAIT_REPORT_EVERY=30

# The last lines of the local Authentik's logs, to see why it did not come up.
# Prints nothing when Authentik does not run in the local compose environment.
print_authentik_logs() {
  command -v docker >/dev/null || return 0
  echo "Last Authentik logs:"
  docker compose -f "$CI_TEST_DIR/docker-compose.yml" logs --no-color --tail 30 server worker 2>/dev/null || true
}

# wait_until <what> <command...>: retries the command until it succeeds. All
# waits share one deadline of AK_E2E_WAIT_TIMEOUT seconds from the first wait.
wait_until() {
  local what="$1"
  shift
  : "${_AK_E2E_WAIT_START:=$SECONDS}"
  local deadline=$((_AK_E2E_WAIT_START + AK_E2E_WAIT_TIMEOUT))
  local next_report=$((SECONDS + AK_E2E_WAIT_REPORT_EVERY))

  until "$@"; do
    if ((SECONDS >= deadline)); then
      echo -e "${RED}$what not ready after ${AK_E2E_WAIT_TIMEOUT}s (AK_E2E_WAIT_TIMEOUT). Aborting...${ENDCOLOR}"
      print_authentik_logs
      exit 1
    fi
    if ((SECONDS >= next_report)); then
      echo -e "${YELLOW}Still waiting for $what ($((SECONDS - _AK_E2E_WAIT_START))s)...${ENDCOLOR}"
      next_report=$((SECONDS + AK_E2E_WAIT_REPORT_EVERY))
    fi
    sleep $AK_E2E_WAIT_INTERVAL
  done
}

authentik_ready() {
  curl -sf -o /dev/null "${AUTHENTIK_URL}/-/health/ready/"
}

flow_exists() {
  curl -sf -H "Authorization: Bearer $AUTHENTIK_BOOTSTRAP_TOKEN" \
    "${AUTHENTIK_URL}/api/v3/flows/instances/$1/" | grep -Eq "\"slug\": ?\"$1\""
}

check_authentik_status() {
  echo "Waiting for Authentik at $AUTHENTIK_URL (up to ${AK_E2E_WAIT_TIMEOUT}s)... "
  wait_until "Authentik" authentik_ready
  echo -e "Authentik is ${GREEN}up and running${ENDCOLOR} ($((SECONDS - _AK_E2E_WAIT_START))s)"
  echo
}

wait_for_default_flows() {
  # Since authentik 2025.8 the worker applies the default blueprints in the
  # background, so the API can be ready before the default flows (and the
  # bootstrap token) exist.
  local slugs=("default-authentication-flow" "default-provider-authorization-explicit-consent" "default-invalidation-flow")
  local slug

  echo "Waiting for the default flows... "
  for slug in "${slugs[@]}"; do
    wait_until "flow $slug" flow_exists "$slug"
  done
  echo -e "Default flows are ${GREEN}available${ENDCOLOR} ($((SECONDS - _AK_E2E_WAIT_START))s)"
  echo
}

build_ak_bin() {
  local arch go_arch go_bin
  go_bin="${GO_BIN:-$(command -v go)}"
  if [ -z "$go_bin" ]; then
    echo -e "${RED}go not found on PATH.${ENDCOLOR} Add it to PATH or set GO_BIN=/path/to/go."
    exit 1
  fi

  arch=$(uname -m)
  if [ "$arch" == "arm64" ]; then
    go_arch="arm64"
  elif [ "$arch" == "x86_64" ]; then
    go_arch="amd64"
  else
    echo "unsuported architecture $arch"
    exit 1
  fi

  echo -n "Building binary... "
  if ! (cd "$REPO_ROOT" && GOARCH=$go_arch "$go_bin" build -o "$AK_CLI_BIN" .); then
    echo -e "Building binary ${RED}FAILED${ENDCOLOR}"
    exit 1
  fi
  echo -e "${GREEN}DONE${ENDCOLOR}"
  echo -e "Built binary ${YELLOW}$AK_CLI_BIN${ENDCOLOR}"
}

create_config() {
  echo -n "Creating config... "
  if ! ak config &>/dev/null <<STDIN
$AUTHENTIK_URL
$AUTHENTIK_BOOTSTRAP_TOKEN
STDIN
  then
    echo -e "${RED}FAILED${ENDCOLOR}"
    exit 1
  fi
  echo -e "${GREEN}DONE${ENDCOLOR}"
  echo -e "Created config file in ${YELLOW}$AK_E2E_HOME/.authentik-cli${ENDCOLOR}"
  echo
}

e2e_setup() {
  _AK_E2E_OWNS_SETUP=1
  AK_E2E_HOME=$(mktemp -d)
  export AK_E2E_HOME

  load_env
  check_authentik_status
  wait_for_default_flows
  build_ak_bin
  create_config

  export AK_E2E_SETUP_DONE=1
}

# Undoes e2e_setup. A no-op in a process that did not run e2e_setup, so a suite
# started by the runner leaves the shared binary and config alone.
e2e_teardown() {
  [[ -z "$_AK_E2E_OWNS_SETUP" ]] && return 0

  echo "Cleaning up..."
  if [ -n "${AK_E2E_HOME:-}" ] && [ -d "$AK_E2E_HOME" ]; then
    echo "rm -r $AK_E2E_HOME" && rm -rf "$AK_E2E_HOME"
  fi

  if [ -f "$AK_CLI_BIN" ]; then
    echo "rm $AK_CLI_BIN" && rm -f "$AK_CLI_BIN"
  fi
}
