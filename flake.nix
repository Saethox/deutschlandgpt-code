{
  description = "DeutschlandGPT Code CLI (deutschlandgpt-code), packaged for Nix";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f (
            import nixpkgs {
              inherit system;
              config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "deutschlandgpt-code";
            }
          )
        );
    in
    {
      packages = forAllSystems (pkgs: rec {
        deutschlandgpt-code = pkgs.callPackage ./package.nix { };
        default = deutschlandgpt-code;
      });

      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = nixpkgs.lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };
      });

      overlays.default = final: _prev: {
        deutschlandgpt-code = final.callPackage ./package.nix { };
      };
    };
}
