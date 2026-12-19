{
  description = "Prism Download Manager — fast multi-connection download manager for Linux";

  inputs = {
    # Pinned to the nixpkgs revision used by the host system (NixOS 27.05,
    # 2026-12-06). WebKitGTK/GTK need to match the system's graphics stack.
    nixpkgs.url = "github:NixOS/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c";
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
        prism = pkgs.callPackage ./package.nix { };
        default = prism;
      });

      overlays.default = final: _prev: {
        prism = final.callPackage ./package.nix { };
      };
    };
}
