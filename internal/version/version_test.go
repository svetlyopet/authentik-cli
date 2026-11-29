package version

import "testing"

func TestString(t *testing.T) {
	origVersion, origAuthentik, origCommit := Version, Authentik, Commit
	t.Cleanup(func() { Version, Authentik, Commit = origVersion, origAuthentik, origCommit })

	if got, want := String(), "authentik-cli dev (Authentik unknown, commit unknown)"; got != want {
		t.Errorf("String() with defaults = %q, want %q", got, want)
	}

	Version, Authentik, Commit = "2026.8.5-2", "2026.8.5", "abc1234"
	if got, want := String(), "authentik-cli 2026.8.5-2 (Authentik 2026.8.5, commit abc1234)"; got != want {
		t.Errorf("String() = %q, want %q", got, want)
	}
}
