### Setup environment for e2e tests

See the [README for running Authentik locally](./ci/integration_tests/README.md)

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

Recommended: protect `main` and require the `authentik-cli-ci-main` checks, so a
release can't be built from untested code.
