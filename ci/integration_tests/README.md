## Setup local Authentik
Creates Postgres and Authentik deployments with Docker compose.

```bash
./ci/integration_tests/ak_bootstrap.sh create
```

The Authentik version defaults to the one matching the SDK pinned in `go.mod`
(see `scripts/version.sh authentik`). You can override it with an environment variable
```bash
AUTHENTIK_TAG=2026.8.5 ./ci/integration_tests/ak_bootstrap.sh create
```

Running `create` again keeps the secrets in `ci/integration_tests/.env`, so the
existing database and API token keep working; only the Authentik version is
refreshed. If `.env` was deleted while the database volume still exists, `create`
stops and asks you to run `destroy` first.

## Remove local Authentik
Removes the Docker resources created by this script.

```bash
./ci/integration_tests/ak_bootstrap.sh destroy
```

## Run e2e tests
Runs the e2e tests against the local Authentik instance. The tests are split into
one suite per managed object (`ak_run_e2e_<object>.sh`). The runner sets up the
environment once, runs every suite, keeps going when one fails and prints a summary.

```bash
./ci/integration_tests/ak_run_e2e.sh            # all suites
./ci/integration_tests/ak_run_e2e.sh user app   # only these suites
./ci/integration_tests/ak_run_e2e_user.sh       # one suite on its own
```

The CLI under test gets its own temporary `HOME`, so the tests never touch your
`~/.authentik-cli`.

The runner waits up to 10 minutes for Authentik to be healthy and to have applied
its default flows; a fresh database runs all migrations first. On a timeout it
prints the last Authentik logs. Settings:

| Variable | Default | Purpose |
|---|---|---|
| `AK_E2E_WAIT_TIMEOUT` | `600` | Seconds to wait for Authentik |
| `GO_BIN` | `go` on `PATH` | Go binary used to build the CLI |

## Add a suite
Create `ak_run_e2e_<object>.sh` (the runner picks it up by name) and make it executable:

```bash
#!/usr/bin/env bash
set -o pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/suite.sh"

create_thing() {
  local test_name="Create thing"
  test_start "$test_name"
  defer_delete thing e2e-thing   # deleted when the suite exits, if it still exists
  ak create thing e2e-thing
  test_result "$test_name" $?
}

run_suite() {
  fixture_tenant e2e-thing-tenant   # prerequisites the suite needs but does not test
  create_thing
}

e2e_suite_main
```

- Run the CLI through `ak`, which uses the e2e config.
- Give objects names no other suite uses, so suites never touch each other's objects.
- Create prerequisites with a fixture from `lib/fixtures.sh` instead of relying on
  another suite having run. Add a new `fixture_<kind>` there when you need one.
- Register every object you create with `defer_delete`, so a failing suite does
  not leave objects behind for the next run.