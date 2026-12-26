// A small service that reports what the end-to-end test needs to know about how it runs.
package main

import (
	"fmt"
	"net/http"
	"os"
	"os/user"
	"path/filepath"

	"golang.org/x/sys/windows/svc"
)

var version, mode string

type service struct{}

// Execute answers Windows directly, which the `native` service manager needs.
func (service) Execute(_ []string, requests <-chan svc.ChangeRequest, status chan<- svc.Status) (bool, uint32) {
	status <- svc.Status{State: svc.Running, Accepts: svc.AcceptStop}
	go serve()
	for r := range requests {
		if r.Cmd == svc.Stop {
			break
		}
	}
	return false, 0
}

func who() string {
	u, err := user.Current()
	if err != nil {
		return err.Error()
	}
	return u.Username
}

func write(name string) error { return os.WriteFile(name, []byte(version+" by "+who()), 0o644) }

func serve() {
	folder := filepath.Dir(os.Args[0])
	answers := map[string]func() any{
		"/version": func() any { return version },
		"/who":     func() any { return who() },
		"/secret":  func() any { return os.Getenv("DB") },
		"/upload":  func() any { return write(filepath.Join(folder, "uploads", version+".txt")) },
		"/stray":   func() any { return write(filepath.Join(folder, "stray.txt")) != nil },
	}
	for path, answer := range answers {
		http.HandleFunc(path, func(w http.ResponseWriter, _ *http.Request) { fmt.Fprint(w, answer()) })
	}
	http.HandleFunc("/health", func(w http.ResponseWriter, _ *http.Request) {
		if mode == "sick" {
			w.WriteHeader(500)
		}
	})
	http.ListenAndServe("127.0.0.1:18080", nil)
}

func main() {
	if len(os.Args) > 1 && os.Args[1] == "migrate" {
		if write(filepath.Join(os.Getenv("DATA_DIR"), "migrated.txt")) != nil || mode == "bad-migration" {
			os.Exit(3)
		}
		return
	}
	if mode == "crash" {
		os.Exit(1)
	}
	if direct, _ := svc.IsWindowsService(); direct {
		svc.Run("", service{})
		return
	}
	serve()
}
