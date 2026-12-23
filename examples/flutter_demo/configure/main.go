// Command configure stores the agent this directory describes on the router.
//
// It is the server-side half of the Flutter demo: writing an agent config, its skills and its
// knowledge are not marked x-client-accessible, so the router refuses them from a phone, and the
// app only ever names the agent this leaves behind. agent.yaml says what runs it and the tools
// the app declares, instructions.md what it is told, skills/ its refund skill and knowledge/ the
// shop's policy; the Go SDK reads them all and syncs them in one request.
//
// ./backend is the other server-side piece, and it stays running: it mints the token a phone
// joins a call with, which is server-side only for the same reason.
//
// Run it from examples/flutter_demo once, and again whenever the directory changes, with the
// key and secret of the Stream app the agent runs in (getstream env --target web writes them to
// .env):
//
//	STREAM_API_KEY=<key> STREAM_API_SECRET=<secret> go run ./configure
package main

import (
	"context"
	"flag"
	"fmt"
	"log"
	"os"
	"os/signal"

	"github.com/GetStream/stream-agents-go/acceleration"
	"github.com/GetStream/stream-agents-go/agents"
)

func main() {
	dir := flag.String("dir", ".", "the agent directory to read")
	flag.Parse()

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt)
	defer stop()

	if err := run(ctx, *dir); err != nil {
		log.Fatal(err)
	}
}

func run(ctx context.Context, dir string) error {
	agent, err := agents.New(agents.Options{Dir: dir})
	if err != nil {
		return err
	}
	config, err := agent.Sync(ctx)
	if err != nil {
		return err
	}
	fmt.Printf("agent      %s (config %s)\n", config.Name, config.Id)

	// agent.yaml cannot say which tools' steps a reply shows, so they are patched on after the
	// sync, which leaves a field it does not mention as it is. issue_refund asks the person
	// first, which shows it whatever this says; lookup_order is shown because it is named here.
	client, err := agent.Client()
	if err != nil {
		return err
	}
	visible := []string{"lookup_order"}
	patched, err := client.PatchAgentConfigWithResponse(ctx, config.Id,
		acceleration.PatchAgentConfigJSONRequestBody{VisibleTools: &visible})
	if err != nil {
		return err
	}
	if patched.JSON200 == nil {
		return fmt.Errorf("the router refused the visible tools: %s", patched.Status())
	}
	fmt.Printf("visible    %v\n", visible)
	fmt.Printf("\nnext       go run ./backend, with the same STREAM_API_KEY and STREAM_API_SECRET\n")
	fmt.Printf("           flutter run --dart-define=STREAM_API_KEY=<the same key>\n")
	return nil
}
