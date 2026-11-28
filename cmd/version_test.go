package cmd

import (
	"bytes"
	"testing"

	"github.com/svetlyopet/authentik-cli/internal/version"
)

// TestVersionCmd checks that `version` and `--version` print the build info
// without a config file or a reachable Authentik server.
func TestVersionCmd(t *testing.T) {
	t.Setenv("HOME", t.TempDir())
	loadConfig()

	for _, args := range [][]string{{"version"}, {"--version"}} {
		t.Run(args[0], func(t *testing.T) {
			var out bytes.Buffer
			rootCmd.SetOut(&out)
			rootCmd.SetArgs(args)

			if err := rootCmd.Execute(); err != nil {
				t.Fatalf("Execute(%v) error: %v", args, err)
			}
			if got, want := out.String(), version.String()+"\n"; got != want {
				t.Errorf("Execute(%v) output = %q, want %q", args, got, want)
			}
		})
	}
}
