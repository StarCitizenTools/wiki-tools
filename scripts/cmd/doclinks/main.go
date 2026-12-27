// Command doclinks checks the relative links in the repository's Markdown files:
// each must lead to a file or directory git knows, and to a heading it has.
//
//	doclinks    # list broken links; exit 1 if there are any
//
// Links to other sites are not checked, so it needs no network.
package main

import (
	"errors"
	"flag"
	"fmt"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"strings"

	"github.com/StarCitizenTools/wiki-tools/scripts/internal/doclinks"
)

func main() {
	root := flag.String("root", "..", "repository root")
	flag.Parse()

	if err := run(*root); err != nil {
		fmt.Fprintln(os.Stderr, "doclinks:", err)
		os.Exit(1)
	}
}

func run(root string) error {
	files, err := repositoryFiles(root)
	if err != nil {
		return err
	}
	problems, err := doclinks.Check(files, func(f string) ([]byte, error) {
		return os.ReadFile(filepath.Join(root, filepath.FromSlash(f)))
	})
	if err != nil {
		return err
	}
	for _, p := range problems {
		fmt.Fprintln(os.Stderr, p)
	}
	if len(problems) > 0 {
		return fmt.Errorf("%d broken link(s)", len(problems))
	}
	fmt.Println("doclinks: every relative link resolves")
	return nil
}

// repositoryFiles lists the files git tracks or would add, without those
// deleted from the working tree.
func repositoryFiles(root string) ([]string, error) {
	out, err := exec.Command("git", "-C", root, "ls-files", "-z", "--cached", "--others", "--exclude-standard").Output()
	if err != nil {
		return nil, fmt.Errorf("git ls-files: %w", err)
	}
	var files []string
	for _, f := range strings.Split(strings.TrimRight(string(out), "\x00"), "\x00") {
		_, err := os.Lstat(filepath.Join(root, filepath.FromSlash(f)))
		if errors.Is(err, fs.ErrNotExist) {
			continue
		}
		if err != nil {
			return nil, err
		}
		files = append(files, f)
	}
	return files, nil
}
