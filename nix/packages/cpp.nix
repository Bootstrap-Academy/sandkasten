{ lib, pkgs, ... }:

let
  flags = "-std=c++20 -O2";

  # Parsing <bits/stdc++.h> takes most of the compile time. GCC uses this
  # precompiled copy if the main file includes the header first. Otherwise, e.g.
  # after an optimize pragma or a conflicting #define, it reads the real header.
  precompiledHeaders = pkgs.runCommand "sandkasten-cpp-precompiled-headers" { } ''
    mkdir -p $out/bits
    echo '#include <bits/stdc++.h>' > main.cpp
    gxx() { env -i PATH=${lib.makeBinPath [ pkgs.gcc ]} TMPDIR="$TMPDIR" g++ ${flags} "$@"; }
    gxx -M main.cpp > dependencies
    header=$(grep -o -m1 '[^ ]*/bits/stdc++\.h' dependencies)
    gxx -x c++-header -o $out/bits/stdc++.h.gch "$header"

    # Fail if GCC does not use the precompiled header.
    echo 'int main() {}' >> main.cpp
    gxx -I$out -H -o main main.cpp 2> headers
    grep -q '^! .*stdc++\.h\.gch$' headers
  '';
in

{
  name = "C++";
  version = "20";
  meta = {
    compiler = {
      name = "GCC";
      version = pkgs.gcc.version;
      inherit (pkgs.gcc.meta) description longDescription homepage;
    };
  };
  default_main_file_name = "code.cpp";

  compile.path = lib.attrValues { inherit (pkgs) gcc; };
  compile.script = ''
    g++ ${flags} -I${precompiledHeaders} -o /program/binary "$1"
  '';

  run.script = ''
    shift
    /program/binary "$@"
  '';

  example = # cpp
    ''
      #include <bits/stdc++.h>

      int main() {
        std::string name;
        std::cin >> name;
        std::cout << "Hello, " << name << "!";
        return 0;
      }
    '';

  test.main_file.content = # cpp
    ''
      #include "foo.cpp"

      int main(int argc, char** argv) {
        std::string s;
        std::cin >> s;
        if (s != "stdin") return 1;

        if (argc-1 != 3) return 2;
        if (strcmp(argv[1], "foo")) return 3;
        if (strcmp(argv[2], "bar")) return 4;
        if (strcmp(argv[3], "baz")) return 5;

        std::ifstream file;
        file.open("test.txt");
        getline(file, s);
        if (s != "hello world") return 6;

        bar();
        return 0;
      }
    '';
  test.files = [
    {
      name = "foo.cpp";
      content = # cpp
        ''
          #include <bits/stdc++.h>
          void bar() {
            std::cout << "OK";
          }
        '';
    }
  ];
}
