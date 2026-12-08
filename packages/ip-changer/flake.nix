{
  description = "IP Changer — rotate your public IP through local Tor instances";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
  };

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        ip-changer = pkgs.callPackage ./package.nix { };
        default = ip-changer;
      });

      overlays.default = final: _prev: {
        ip-changer = final.callPackage ./package.nix { };
      };
    };
}
