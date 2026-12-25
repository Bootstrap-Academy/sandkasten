{ lib, pkgs, ... }:

let
  inherit (pkgs) kotlin jdk;

  # Same call as in bin/kotlinc, but without its preloader: its class loader
  # keeps the JVM from using the class data archive below.
  javaFlags = "-Xmx512M -Xms128M -XX:+UseSerialGC -XX:TieredStopAtLevel=1";
  compiler = "-cp ${kotlin}/lib/kotlin-compiler.jar org.jetbrains.kotlin.cli.jvm.K2JVMCompiler -kotlin-home ${kotlin}";

  # Most of the time goes into loading the classes of the compiler. The archive
  # holds them ready to use. The JVM ignores it if it does not fit, e.g. if the
  # modification time of the compiler differs; -Xlog:disable keeps the warning
  # about that out of the compiler output.
  classArchive = pkgs.runCommand "sandkasten-kotlin-class-archive" { } ''
    cat > code.kt <<'EOF'
    import java.util.Scanner

    data class Item(val name: String, val count: Int)

    fun main() {
      val scanner = Scanner(System.`in`)
      val items = mutableListOf<Item>()
      while (scanner.hasNext()) items.add(Item(scanner.next(), items.size))
      val byName = items.groupBy { it.name }.mapValues { (_, v) -> v.sumOf { it.count } }
      for ((name, count) in byName.toList().sortedBy { it.second }) println("$name: $count")
      println(when { items.isEmpty() -> "none"; else -> items.joinToString { it.name } })
    }
    EOF
    ${jdk}/bin/java ${javaFlags} -XX:ArchiveClassesAtExit=$out ${compiler} \
      -include-runtime -d program.jar code.kt
  '';
in

{
  name = "Kotlin";
  version = pkgs.kotlin.version;
  meta = { inherit (pkgs.kotlin.meta) description longDescription homepage; };
  default_main_file_name = "code.kt";

  compile.path = lib.attrValues { inherit (pkgs) coreutils jdk; };
  compile.script = ''
    java -Xlog:disable ${javaFlags} -XX:SharedArchiveFile=${classArchive} ${compiler} \
      -include-runtime -d /program/program.jar "$@"
  '';

  run.path = lib.attrValues { inherit (pkgs) coreutils kotlin; };
  run.script = ''
    shift
    kotlin /program/program.jar "$@"
  '';

  example = # kotlin
    ''
      fun main() {
        val name = readln()
        println("Hello, " + name + "!")
      }
    '';
  test.main_file.content = # kotlin
    ''
      import foo.bar;

      fun main() {
          bar()
      }
    '';
  test.files = [
    {
      name = "foo.kt";
      content = # kotlin
        ''
          package foo;

          fun bar() {
            println("OK")
          }
        '';
    }
  ];
}
