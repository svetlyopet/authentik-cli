// Package version holds build information injected at link time via
// -ldflags "-X github.com/svetlyopet/authentik-cli/internal/version.<Var>=<value>".
package version

import (
	"fmt"

	"github.com/svetlyopet/authentik-cli/internal/constants"
)

var (
	// Version is the CLI release version, e.g. 2026.8.5-1.
	Version = "dev"
	// Authentik is the Authentik version of the SDK the CLI was built with, e.g. 2026.8.5.
	Authentik = "unknown"
	// Commit is the short git commit the CLI was built from.
	Commit = "unknown"
)

// String returns the human-readable build information.
func String() string {
	return fmt.Sprintf("%s %s (Authentik %s, commit %s)", constants.CmdName, Version, Authentik, Commit)
}
