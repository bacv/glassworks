{
  description = "Glassworks: a game in an abandoned glass factory, for Logos Basecamp";

  nixConfig = {
    extra-substituters = [ "https://cache.nix.logos.co/public" ];
    extra-trusted-public-keys = [ "public:zaDAOkd+E3cQyFm9J7qejQYd9HoLJc1SJvnk68hNWeI=" ];
  };

  inputs = {
    logos-module-builder.url = "github:logos-co/logos-module-builder";
    delivery_module.url = "github:logos-co/logos-delivery-module/c35b100c7837d4ba4b4b324097fd28bbe70ac2ca";
  };

  outputs = inputs@{ logos-module-builder, ... }:
    let
      version = "4.8-stable";
      release = {
        aarch64-linux = { file = "linux_release.arm64"; sha256 = "db7d7d06119746bfc039cf647f54cf751326271d172c1a9c668e74eaac99d15b"; };
        x86_64-linux = { file = "linux_release.x86_64"; sha256 = "b82e14a8372e07ac58abf333459175bbe2c156e2c66258390dcc7adb4900a535"; };
        aarch64-darwin = { file = "macos_release.arm64"; sha256 = "6daf29e72ac0d77c2125573208bbf5e65692dcad419b9f6293208bb897f9d782"; };
      };
      godot = pkgs: system:
        pkgs.runCommand "godot-${version}" {
          engine = pkgs.fetchurl {
            url = "https://github.com/bacv/glassworks/releases/download/world/godot-${version}-${release.${system}.file}";
            inherit (release.${system}) sha256;
          };
        } ''
          mkdir $out
          if [ "${if pkgs.stdenv.isDarwin then "mac" else "linux"}" = mac ]; then
            mkdir -p $out/Godot.app/Contents/MacOS $out/Godot.app/Contents/Resources
            cp $engine $out/Godot.app/Contents/MacOS/godot
            cp ${./tools/mac/Info.plist} $out/Godot.app/Contents/Info.plist
            cp ${./tools/mac/icon.icns} $out/Godot.app/Contents/Resources/icon.icns
            chmod 755 $out/Godot.app/Contents/MacOS/godot
          else
            cp $engine $out/godot
            chmod 755 $out/godot
          fi
        '';
      world = builtins.fromJSON (builtins.readFile ./world.json);
      pack = pkgs:
        pkgs.runCommand "glassworks-world" {
          pck = pkgs.fetchurl {
            url = "https://github.com/bacv/glassworks/releases/download/world/${world.file}";
            inherit (world) sha256;
          };
        } ''
          tree=$(bash ${./tools/tree.sh} ${./game})
          if [ "$tree" != "${world.tree}" ]; then
            echo "game/ has changed since world.json was written: run tools/pack.sh"
            exit 1
          fi
          cp $pck $out
        '';
      sherpa = "https://github.com/k2-fsa/sherpa-onnx";
      speech = {
        aarch64-linux = { file = "linux-aarch64-shared-cpu"; sha256 = "1d2aa0aa974438cca101bb7cbf54995bf305ac0f6992d058f2b3fe29b5c2008c"; loader = "/lib/ld-linux-aarch64.so.1"; };
        x86_64-linux = { file = "linux-x64-shared"; sha256 = "aa6c181dc00285bb56ad0c9d7dcce77e536d44e265f96cb87da29cc8761ab242"; loader = "/lib64/ld-linux-x86-64.so.2"; };
        aarch64-darwin = { file = "osx-arm64-shared"; sha256 = "9a4eed2cc5315d1de1edd5bba8c826605f1c2e319410c50c900f1b5df172751c"; };
        x86_64-darwin = { file = "osx-x64-shared"; sha256 = "eeec93f462987619adfa83799fecf81c7a919566909948f2bbfc241fba706397"; };
      };
      voice = pkgs: system:
        let
          kit = speech.${system};
          engine = pkgs.fetchurl { url = "${sherpa}/releases/download/v2.0.4/sherpa-onnx-v2.0.4-${kit.file}-lib.tar.bz2"; inherit (kit) sha256; };
          header = pkgs.fetchurl { url = "https://raw.githubusercontent.com/k2-fsa/sherpa-onnx/v2.0.4/sherpa-onnx/c-api/c-api.h"; sha256 = "584fab7e0a2e5efc2655fcf181f5949bf2fb506fbec0994c042cdf57b3ed277b"; };
          kokoro = "https://huggingface.co/csukuangfj/kokoro-int8-multi-lang-v1_0/resolve/57adb37fc0e8d4bd430cfc1b8f8c2294945b9af2";
          model = {
            "model.int8.onnx" = pkgs.fetchurl { url = "${kokoro}/model.int8.onnx"; sha256 = "75635ea3b85a32d00094dcdd61a258aba87c160f7c264c304a7b3ae9d734195e"; };
            "tokens.txt" = pkgs.fetchurl { url = "${kokoro}/tokens.txt"; sha256 = "6ebb6bb288f20f3ae8d004d3c2ca27697da27c037d75e81a60e2a6a663f95425"; };
            "LICENSE" = pkgs.fetchurl { url = "${kokoro}/LICENSE"; sha256 = "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30"; };
            "lexicon-us-en.txt" = pkgs.fetchurl { url = "${kokoro}/lexicon-us-en.txt"; sha256 = "7daaab53a181be9885b853a8582bf1838186317e5dadacbcef9c426d6fa0da14"; };
            "voices.bin" = pkgs.fetchurl { url = "${kokoro}/voices.bin"; sha256 = "1c5a5b983d3d50d8586d437a51f3faa2da7919ce76a013c081e65671a3447c29"; };
          };
        in
        pkgs.stdenv.mkDerivation {
          name = "glassworks-voice";
          dontUnpack = true;
          dontFixup = true;
          nativeBuildInputs = [ pkgs.python3 ] ++ pkgs.lib.optional pkgs.stdenv.isLinux pkgs.patchelf;
          installPhase = ''
            mkdir -p engine model $out
            tar -xjf ${engine} -C engine --strip-components=1
            ${pkgs.lib.concatStringsSep "\n" (pkgs.lib.mapAttrsToList (name: file: "cp ${file} model/${name}") model)}
            cp ${header} c-api.h
            cp engine/lib/libsherpa-onnx-c-api.* engine/lib/libonnxruntime.* $out/
            mkdir $out/shared
            cp model/model.int8.onnx model/tokens.txt model/LICENSE $out/shared/
            chmod -R u+w $out
            python3 ${./tools/lexicon.py} model $out/shared
            $CC -O2 -Wall -I . -o $out/mouth ${./voice/mouth.c} -L $out -lsherpa-onnx-c-api \
              ${if pkgs.stdenv.isDarwin then "-Wl,-rpath,@loader_path" else "-Wl,-rpath,'$ORIGIN' -Wl,--allow-shlib-undefined"}
            printf '1\t3\t%s\thəlˈO, ðɪs ɪz ðə ɡlˈæswˌɜɹks spˈikɪŋ.\n' "$PWD/try.wav" > try.txt
            ${if pkgs.stdenv.isDarwin then "" else "LD_LIBRARY_PATH=${pkgs.lib.makeLibraryPath [ pkgs.stdenv.cc.cc ]}"} $out/mouth $out/shared 3 < try.txt | tee said.txt
            grep -q "^made 1 " said.txt
            test -s try.wav
            ${if pkgs.stdenv.isDarwin then "otool -L $out/mouth" else "patchelf --set-interpreter ${kit.loader} --set-rpath '$ORIGIN' $out/mouth"}
          '';
        };
      game = logos-module-builder.lib.mkLogosModule {
        src = ./module;
        configFile = ./module/metadata.json;
        flakeInputs = inputs;
        postFixup = { pkgs, system }: ''
          mkdir -p $out/lib/game
          cp -R ${godot pkgs system}/. $out/lib/game/
          cp ${./game/hunt.json} $out/lib/game/hunt.json
          chmod -R u+w $out/lib/game
          mkdir -p $out/share/logos/game
          cp ${pack pkgs} $out/share/logos/game/game.pck
          chmod -R u+w $out/share/logos/game
        '';
      };
      app = logos-module-builder.lib.mkLogosQmlModule {
        src = ./app;
        configFile = ./app/metadata.json;
        flakeInputs = inputs // { glassworks_core = game; };
      };
    in
    {
      packages = builtins.mapAttrs (system: p: p // {
        voice = voice logos-module-builder.inputs.nixpkgs.legacyPackages.${system} system;
        module = game.packages.${system}.install;
        module-portable = game.packages.${system}.install-portable;
        module-lgx = game.packages.${system}.lgx;
        module-lgx-portable = game.packages.${system}.lgx-portable;
      }) (builtins.intersectAttrs release app.packages);
      inherit (app) apps devShells;
    };
}
