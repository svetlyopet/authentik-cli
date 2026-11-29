package cmd

import (
	"fmt"
	"os"

	"github.com/spf13/cobra"
	"github.com/spf13/viper"
	c "github.com/svetlyopet/authentik-cli/cmd/create"
	d "github.com/svetlyopet/authentik-cli/cmd/delete"
	g "github.com/svetlyopet/authentik-cli/cmd/get"
	u "github.com/svetlyopet/authentik-cli/cmd/update"
	"github.com/svetlyopet/authentik-cli/internal/ak"
	"github.com/svetlyopet/authentik-cli/internal/ak/authentik"
	"github.com/svetlyopet/authentik-cli/internal/constants"
	"github.com/svetlyopet/authentik-cli/internal/version"
)

var cfgFile string

var rootCmd = &cobra.Command{
	Use:   constants.CmdName,
	Short: "A CLI tool for managing Authentik",
	Long: fmt.Sprintf(`%s is a CLI that enables managing resources
in Authentik deployments to create more complex setups
and enable multi-tenancy and automation`, constants.CmdName),
}

func Execute() {
	loadConfig()

	err := rootCmd.Execute()
	if err != nil {
		os.Exit(1)
	}
}

func addSubcommands() {
	rootCmd.AddCommand(configCmd())
	rootCmd.AddCommand(c.CreateCmd())
	rootCmd.AddCommand(d.DeleteCmd())
	rootCmd.AddCommand(g.GetCmd())
	rootCmd.AddCommand(u.UpdateCmd())
	rootCmd.AddCommand(versionCmd())

	rootCmd.Version = version.Version
	rootCmd.SetVersionTemplate(version.String() + "\n")
}

func loadConfig() {
	cobra.OnInitialize(readCfgFile)
	addSubcommands()

	rootCmd.PersistentFlags().StringVar(&cfgFile, "config", "", fmt.Sprintf("config file (default is $HOME/%s)", constants.CfgFilename))
}

func readCfgFile() {
	if cfgFile != "" {
		// Use config file from the flag.
		viper.SetConfigFile(cfgFile)
	} else if homeDir, err := os.UserHomeDir(); err == nil {
		// Search config in home directory. Without a home directory there is no
		// default config; commands that need one fail later with a clear error.
		viper.AddConfigPath(homeDir)
		viper.SetConfigType("yaml")
		viper.SetConfigName(constants.CfgFilename)
	}

	viper.AutomaticEnv() // read in environment variables that match

	// If a config file is found, read it in.
	_ = viper.ReadInConfig()

	authentikUrl := viper.GetString("url")
	authentikToken := viper.GetString("token")

	ak.Repo = authentik.New(authentikUrl, authentikToken)
}
