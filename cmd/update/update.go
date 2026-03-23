package update

import (
	"fmt"
	"os"
	"os/exec"

	"github.com/spf13/cobra"
)

func NewCommand() *cobra.Command {
	return &cobra.Command{
		Use:   "update",
		Short: "Update eva to the latest version (via install.sh)",
		Run: func(cmd *cobra.Command, args []string) {
			fmt.Println("Updating eva...")

			c := exec.Command("sh", "-c",
				`gh api repos/lucmahoux/EVA/contents/install.sh -H "Accept: application/vnd.github.raw" | sh`)
			c.Stdout = os.Stdout
			c.Stderr = os.Stderr
			c.Stdin = os.Stdin

			if err := c.Run(); err != nil {
				fmt.Println("Update failed:", err)
				os.Exit(1)
			}

			fmt.Println("eva updated successfully.")
		},
	}
}
