{
  lib,
  pkgs,
  ...
}:

let
  dotnet-sdk = pkgs.dotnet-sdk_10;

  env = {
    # Since .NET 8 the CLI only accepts an existing home directory; without one
    # it stops with "The user's home directory could not be determined".
    HOME = "/tmp/.dotnet";
    DOTNET_CLI_HOME = "/tmp/.dotnet";
    DOTNET_CLI_TELEMETRY_OPTOUT = "1";
    DOTNET_NOLOGO = "1";
    # The regions GC of .NET 7+ reserves 256 GB of address space up front, far
    # above the address space limit nsjail sets (4096 MB by default), so the CLI
    # and MSBuild abort with "Out of memory". 1 GB covers the largest memory
    # limit of a job; with it, restore, build and run work down to 3072 MB.
    DOTNET_GCRegionRange = "0x40000000";
    # W^X (default since .NET 7) maps JIT code through a memory file that
    # outgrows the 16 MB file size limit of a job.
    DOTNET_EnableWriteXorExecute = "0";
  };

  # Without build servers and extra nodes, MSBuild stays below the limit of
  # 256 open files per job.
  msbuildFlags = "--disable-build-servers -p:UseSharedCompilation=false -nodeReuse:false -m:1";
in

{
  name = "C#";
  version = dotnet-sdk.version;
  meta = { inherit (dotnet-sdk.meta) homepage; };
  default_main_file_name = "code.cs";

  compile.path = lib.attrValues {
    inherit (pkgs) coreutils;
    inherit dotnet-sdk;
  };
  compile.environment = env;
  compile.script = ''
    cp $(ls -A) /tmp
    mkdir -p "$HOME"
    cd /tmp
    dotnet new console -o . --no-restore
    rm Program.cs
    dotnet restore ${msbuildFlags}
    dotnet build --no-restore ${msbuildFlags} -o /program
  '';

  run.path = lib.attrValues { inherit dotnet-sdk; };
  run.environment = env;
  run.script = ''
    shift
    dotnet /program/*.dll "$@"
  '';

  example = # csharp
    ''
      string name = Console.In.ReadLine();
      Console.WriteLine("Hello, " + name + "!");
    '';

  test.main_file.content = # csharp
    ''
      using System;

      public class Test {
          public static int Main(string[] args) {
              string s = Console.In.ReadLine();
              if (s != "stdin") return 1;

              if (args.Length != 3) return 2;
              if (args[0] != "foo") return 3;
              if (args[1] != "bar") return 4;
              if (args[2] != "baz") return 5;

              s = File.ReadAllText("test.txt");
              if (s != "hello world") return 6;

              Foo.bar();
              return 0;
          }
      }
    '';
  test.files = [
    {
      name = "foo.cs";
      content = # csharp
        ''
          using System;

          public class Foo {
            public static void bar() {
              Console.WriteLine("OK");
            }
          }
        '';
    }
  ];
}
