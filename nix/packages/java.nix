{ lib, pkgs, ... }:

{
  name = "Java";
  version = pkgs.jdk.version;
  meta = { inherit (pkgs.jdk.meta) homepage; };
  default_main_file_name = "code.java";

  compile.path = lib.attrValues { inherit (pkgs) coreutils gnugrep jdk; };
  compile.script = ''
    set -e
    # By default the JVM sizes its reservations by the RAM of the host. Together
    # they exceed the address space limit nsjail sets (4096 MB by default), and
    # javac or javap randomly die with "insufficient memory".
    jvm=(
      -J-XX:+UseSerialGC
      -J-Xmx640m
      -J-XX:CompressedClassSpaceSize=128m
      -J-XX:ReservedCodeCacheSize=128m
    )
    javac "''${jvm[@]}" -d /program "$1"
    for file in /program/*.class; do
      cls=$(basename "$file" .class)
      if javap "''${jvm[@]}" -public "$file" | grep -q '^  public static void main(java.lang.String\[\])'; then
        echo "$cls" > /program/.main
        break
      fi
    done
    if ! [[ -f /program/.main ]]; then
      echo "Could not find main class"
      exit 1
    fi
    if [[ $# -gt 1 ]]; then
      javac "''${jvm[@]}" -d /program "$@"
    fi
  '';

  run.path = lib.attrValues {
    inherit (pkgs)
      coreutils
      gnugrep
      gawk
      jdk
      ;
  };
  run.script = ''
    shift
    mem=$(grep 'address space' /proc/self/limits | awk '{print $5}')
    mem=$((mem/128))
    java -Xms$mem -Xmx$mem -cp /program "$(cat /program/.main)" "$@"
  '';

  example = # java
    ''
      import java.util.Scanner;

      class Example {
        public static void main(String[] args) {
          Scanner s = new Scanner(System.in);
          String name = s.next();
          System.out.println("Hello, " + name + "!");
        }
      }
    '';

  test.main_file.content = # java
    ''
      import java.io.IOException;
      import java.util.Scanner;
      import java.nio.file.Files;
      import java.nio.file.Paths;

      class FooBar {
        public static void main(String[] args) throws IOException {
          Scanner s = new Scanner(System.in);
          if (!s.next().equals("stdin")) System.exit(1);

          if (args.length != 3) System.exit(2);
          if (!args[0].equals("foo")) System.exit(3);
          if (!args[1].equals("bar")) System.exit(4);
          if (!args[2].equals("baz")) System.exit(5);

          String content = Files.readString(Paths.get("test.txt"));
          if (!content.equals("hello world")) System.exit(6);

          Foo.bar();
        }
      }
    '';
  test.files = [
    {
      name = "Foo.java";
      content = # java
        ''
          public class Foo {
            public static void bar() {
              System.out.print("OK");
            }
          }
        '';
    }
  ];
}
