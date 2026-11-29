package cmd

import (
	"bytes"
	"sync"
	"testing"

	"github.com/svetlyopet/authentik-cli/internal/version"
)

var setupRootOnce sync.Once

// executeRoot runs the root command with args and returns its output.
// loadConfig registers subcommands and initializers, so it must run only once.
func executeRoot(t *testing.T, args ...string) string {
	t.Helper()
	setupRootOnce.Do(loadConfig)

	var out bytes.Buffer
	rootCmd.SetOut(&out)
	rootCmd.SetErr(&out)
	rootCmd.SetArgs(args)
	t.Cleanup(func() {
		rootCmd.SetOut(nil)
		rootCmd.SetErr(nil)
		rootCmd.SetArgs(nil)
	})

	if err := rootCmd.Execute(); err != nil {
		t.Fatalf("Execute(%v) error: %v, output: %q", args, err, out.String())
	}
	return out.String()
}

// TestVersionCmd checks that `version` and `--version` print the build info
// without a config file or a reachable Authentik server.
func TestVersionCmd(t *testing.T) {
	cases := []struct {
		name string
		home string
		args []string
	}{
		{name: "version without config", home: t.TempDir(), args: []string{"version"}},
		{name: "--version without config", home: t.TempDir(), args: []string{"--version"}},
		{name: "version with HOME unset", home: "", args: []string{"version"}},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			t.Setenv("HOME", tc.home)

			if got, want := executeRoot(t, tc.args...), version.String()+"\n"; got != want {
				t.Errorf("Execute(%v) output = %q, want %q", tc.args, got, want)
			}
		})
	}
}
