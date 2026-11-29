### Setup environment for e2e tests

See the [README for running Authentik locally](./ci/integration_tests/README.md),
which also covers running single suites and adding one.

### Setup git hooks

Install [gitleaks](https://github.com/gitleaks/gitleaks) locally.

Setup the git hooks
```bash
make git-hooks
```

### Mock generation

Generate mocks the interfaces
```bash
make mocks
```

### Run unit tests

Execute tests and save results to a coverage file(optional)
```bash
make test
```

Run the tests for the release version script
```bash
make test-scripts
```

### Code coverage

Install the Cobertura code coverage tool
```bash
make coverage
```

Nice local UI view for looking at code coverage per package
```bash
make html-coverage
```

### Releasing

Releases are versioned `v<authentik>-<N>`, where `<authentik>` is the Authentik
version of the SDK (`goauthentik.io/api/v3`) pinned in `go.mod`. All versions are
derived by `scripts/version.sh`; see the comment at its top. Releases are made only
from `main` by the `authentik-cli-release` workflow, which also creates the tag.
**Never push release tags by hand.**

- **New Authentik version:** Dependabot opens a PR bumping the SDK, 7 days after
  the SDK is published (cooldown). CI runs the
  unit and e2e tests against the matching Authentik server. Merging the PR releases
  `<authentik>-1`. If the PR fails the *Verify Authentik release exists* step with
  "Authentik has no release", the SDK has no matching Authentik release: close the
  PR. If it says "could not check", the GitHub API was unreachable: re-run the job.
- **CLI-only changes:** Actions → *authentik-cli-release* → *Run workflow* on `main`
  releases the next `<authentik>-<N>`.
- **Failed release:** run the workflow manually again. If it failed after the tag
  was pushed, delete the tag first (`git push origin :refs/tags/v<version>`).

### CI and merging

`main` is protected by the `protect-main` ruleset: changes land only through PRs,
merged by squash or rebase, after the `test-ci`, `changes` and `test-e2e` checks
pass on a branch that is up to date with `main`. When a PR falls behind, use
*Update branch* → *Update with rebase* (or comment `@dependabot rebase` on
Dependabot PRs), and CI runs again.

The e2e tests start an Authentik server, so they only run when needed:

- **Pull requests:** only if the PR changes Go code, `go.mod`/`go.sum`, the
  `Makefile`, `ci/integration_tests/`, `scripts/version.sh` or `ci-main.yml`, and
  not while the PR is a draft. The `changes` job's summary says why it ran or not.
- **Releases:** always, before anything is published.
- **Weekly** (Mondays) and on manual runs of *authentik-cli-ci-main*: always, to
  catch changes outside the repo, such as a moved Docker image tag.
- **Pushes to `main`:** never, because the PR already tested the same code.
