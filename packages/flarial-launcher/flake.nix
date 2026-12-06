{
  description = "Flarial Launcher for Linux";

  inputs = {
    # Keep this at the nixpkgs revision used by the host system. The launcher
    # is a self-contained .NET build, but it still dlopens the host-style
    # fontconfig and OpenGL/GLX libraries. An older nixpkgs (26.05) links a
    # libglvnd/fontconfig that fails GLX initialisation on current systems:
    # Avalonia then falls back to its software renderer, which shows a blank
    # lavender window and spins a core at 100%. Matching the system nixpkgs
    # (NixOS 27.05, 2026-12-01) fixes both the blank window and the fontconfig
    # warnings.
    nixpkgs.url = "github:NixOS/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c";
  };

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        flarial-launcher = pkgs.callPackage ./package.nix { };
        default = flarial-launcher;
      });

      overlays.default = final: _prev: {
        flarial-launcher = final.callPackage ./package.nix { };
      };
    };
}
