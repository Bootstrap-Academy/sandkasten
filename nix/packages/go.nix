{ lib, pkgs, ... }:

let
  # Go ships no compiled standard library, so without a cache every build
  # compiles it again. Packages that need cgo are left out, since there is no C
  # compiler in the sandbox.
  stdCache = pkgs.runCommand "sandkasten-go-std-cache" { } ''
    go() { env -i PATH=${lib.makeBinPath [ pkgs.go ]} HOME="$TMPDIR" GOCACHE=$out go "$@"; }
    mkdir $out
    go list -f '{{$cgo := eq .ImportPath "runtime/cgo"}}{{range .Deps}}{{if eq . "runtime/cgo"}}{{$cgo = true}}{{end}}{{end}}{{if and .GoFiles (not $cgo)}}{{.ImportPath}}{{end}}' std > packages
    go build $(cat packages)
    rm -f $out/trim.txt
  '';
in

{
  name = "Go";
  version = pkgs.go.version;
  meta = { inherit (pkgs.go.meta) description homepage; };
  default_main_file_name = "code.go";

  compile.path = lib.attrValues { inherit (pkgs) coreutils go; };
  compile.environment.HOME = "/tmp";
  compile.environment.GOCACHE = "/tmp/go-cache";
  compile.script = ''
    # Go writes the results for the program itself into the cache as well.
    cp -rs ${stdCache} "$GOCACHE"
    chmod u+w "$GOCACHE" "$GOCACHE"/*/
    # Keep Go from looking for outdated cache entries.
    printf %s "$EPOCHSECONDS" > "$GOCACHE/trim.txt"
    go build -o /program/binary "$1"
  '';

  run.script = ''
    shift
    /program/binary "$@"
  '';

  example = # go
    ''
      package main

      import "fmt"

      func main() {
        var name string
        fmt.Scanln(&name)
        fmt.Printf("Hello, %s!\n", name)
      }
    '';

  test.main_file.content = # go
    ''
      package main

      import "fmt"
      import "os"

      func main() {
        var stdin string
        fmt.Scanln(&stdin)
        if stdin != "stdin" { os.Exit(1) }

        if len(os.Args) != 4 || os.Args[1] != "foo" || os.Args[2] != "bar" || os.Args[3] != "baz" {
          os.Exit(2)
        }

        dat, err := os.ReadFile("test.txt")
        if err != nil || string(dat) != "hello world" { os.Exit(3) }

        fmt.Println("OK")
      }
    '';
  # TODO: test imports
  test.files = [ ];
}
