// A small service that reports what the end-to-end test needs to know about how it runs.
package main

import (
	"fmt"
	"net/http"
	"os"
	"os/user"
	"path/filepath"
)

var version, mode string

func who() string {
	u, err := user.Current()
	if err != nil {
		return err.Error()
	}
	return u.Username
}

func main() {
	if len(os.Args) > 1 && os.Args[1] == "migrate" {
		note := fmt.Sprintf("%s by %s", version, who())
		if err := os.WriteFile(filepath.Join(os.Getenv("DATA_DIR"), "migrated.txt"), []byte(note), 0o644); err != nil {
			fmt.Println(err)
			os.Exit(1)
		}
		if mode == "bad-migration" {
			os.Exit(3)
		}
		return
	}
	if mode == "crash" {
		os.Exit(1)
	}
	http.HandleFunc("/health", func(w http.ResponseWriter, _ *http.Request) {
		if mode == "sick" {
			w.WriteHeader(500)
		}
	})
	http.HandleFunc("/version", func(w http.ResponseWriter, _ *http.Request) { fmt.Fprint(w, version) })
	http.HandleFunc("/who", func(w http.ResponseWriter, _ *http.Request) { fmt.Fprint(w, who()) })
	http.HandleFunc("/secret", func(w http.ResponseWriter, _ *http.Request) { fmt.Fprint(w, os.Getenv("DB")) })
	http.HandleFunc("/upload", func(w http.ResponseWriter, _ *http.Request) {
		fmt.Fprint(w, os.WriteFile(filepath.Join("uploads", version+".txt"), []byte(version), 0o644))
	})
	http.HandleFunc("/stray", func(w http.ResponseWriter, _ *http.Request) {
		fmt.Fprint(w, os.WriteFile("stray.txt", []byte("x"), 0o644) != nil)
	})
	http.ListenAndServe("127.0.0.1:18080", nil)
}
