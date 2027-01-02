// Command deadlinks checks the links in the web citations of the wiki, looks
// for archived copies of the dead ones, and writes a plan of the edits that
// mark them.
//
//	deadlinks           # check the next links, and write the plan
//	deadlinks -diff     # same, and exit 1 if an edit is pending
//
// It does not write to the wiki. Applying the plan goes through the MediaWiki
// MCP server, after someone has read it.
package main

import (
	"context"
	"flag"
	"fmt"
	"os"
	"os/signal"
	"slices"
	"strings"
	"syscall"
	"time"

	"github.com/StarCitizenTools/wiki-tools/scripts/internal/deadlinks"
	"github.com/StarCitizenTools/wiki-tools/scripts/internal/mediawiki"
)

const (
	wikiEndpoint = "https://starcitizen.tools/api.php"
	userAgent    = "Mozilla/5.0 (compatible; StarCitizenTools-wiki-tools/1.0; +https://github.com/StarCitizenTools/wiki-tools)"
)

func main() {
	if err := run(); err != nil {
		fmt.Fprintln(os.Stderr, "error:", err)
		os.Exit(1)
	}
}

func run() error {
	var (
		out        = flag.String("out", "out/deadlinks.json", "path to write the plan to")
		statePath  = flag.String("state", "out/deadlinks-state.json", "path of the results that one run hands to the next")
		limit      = flag.Int("limit", 300, "most links to check, and most copies to look for, in this run")
		match      = flag.String("match", "", "check only links that contain this, such as robertsspaceindustries.com/pledge")
		namespaces = flag.String("namespaces", "0|3006|3016", "namespaces to read: articles, guides and updates")
		confirm    = flag.Duration("confirm", 24*time.Hour, "a link is dead when two checks at least this far apart say so")
		recheck    = flag.Duration("recheck", 30*24*time.Hour, "leave out links checked within this time")
		minCites   = flag.Int("min-citations", 5000, "refuse to run on fewer citations than this")
		doDiff     = flag.Bool("diff", false, "exit 1 if the plan has edits")
	)
	flag.Parse()

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	client, err := mediawiki.New(mediawiki.Config{Endpoint: wikiEndpoint, UserAgent: userAgent})
	if err != nil {
		return err
	}
	defer client.Close()

	state, err := deadlinks.LoadState(*statePath)
	if err != nil {
		return fmt.Errorf("reading %s: %w", *statePath, err)
	}
	pages, err := deadlinks.Scan(ctx, client, *namespaces)
	if err != nil {
		return err
	}
	total := 0
	for _, p := range pages {
		total += len(p.Citations)
	}
	progress("%d citations on %d pages", total, len(pages))
	if total < *minCites {
		return fmt.Errorf("refusing to run: only %d citations, expected at least %d (the API may be degraded; override with -min-citations)", total, *minCites)
	}

	save := func() error { return deadlinks.WriteJSON(*statePath, state) }
	r := &deadlinks.Runner{State: state, Get: deadlinks.NewFetcher(userAgent).Get, Save: save, Progress: progress}
	due := deadlinks.Choose(pages, state, time.Now(), *confirm, *recheck)
	due = slices.DeleteFunc(due, func(l string) bool { return !strings.Contains(l, *match) })
	r.Check(ctx, due, *limit)

	wanted := deadlinks.Wanted(pages, state, time.Now(), *confirm, *recheck)
	wanted = slices.DeleteFunc(wanted, func(w deadlinks.Want) bool { return !strings.Contains(w.Link, *match) })
	r.Search(ctx, wanted[:min(len(wanted), *limit)])

	if err := save(); err != nil {
		return err
	}
	if err := ctx.Err(); err != nil {
		return fmt.Errorf("stopped; the results so far are saved, and the next run continues: %w", err)
	}

	plan := deadlinks.Build(pages, state, time.Now(), *confirm)
	if err := deadlinks.WriteJSON(*out, plan); err != nil {
		return err
	}
	edits, copies := 0, 0
	for _, p := range plan.Pages {
		for _, e := range p.Edits {
			edits++
			if e.Copy != nil {
				copies++
			}
		}
	}
	progress("plan: %d citations to mark on %d pages (%d with a copy)", edits, len(plan.Pages), copies)
	progress("      %d links wait for a second check, %d need a person", len(plan.Waiting), len(plan.Review))
	progress("wrote %s", *out)
	if *doDiff && edits > 0 {
		os.Exit(1)
	}
	return nil
}

func progress(format string, args ...any) { fmt.Fprintf(os.Stderr, format+"\n", args...) }
