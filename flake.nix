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
        module = game.packages.${system}.install;
        module-portable = game.packages.${system}.install-portable;
        module-lgx = game.packages.${system}.lgx;
        module-lgx-portable = game.packages.${system}.lgx-portable;
      }) (builtins.intersectAttrs release app.packages);
      inherit (app) apps devShells;
    };
}
