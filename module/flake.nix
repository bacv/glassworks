{
  description = "Glassworks Core: the game and its Logos module, as a package of its own";

  nixConfig = {
    extra-substituters = [ "https://cache.nix.logos.co/public" ];
    extra-trusted-public-keys = [ "public:zaDAOkd+E3cQyFm9J7qejQYd9HoLJc1SJvnk68hNWeI=" ];
  };

  inputs = {
    logos-module-builder.url = "github:logos-co/logos-module-builder";
    delivery_module.url = "github:logos-co/logos-delivery-module/c35b100c7837d4ba4b4b324097fd28bbe70ac2ca";
  };

  outputs = inputs:
    let
      all = (import ../flake.nix).outputs inputs;
    in
    {
      packages = builtins.mapAttrs (_: p: {
        default = p.module-lgx-portable;
        lgx = p.module-lgx;
        lgx-portable = p.module-lgx-portable;
      }) all.packages;
    };
}
