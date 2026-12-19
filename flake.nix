{
  description = "Zayaan's NixOS Config";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    niri.url = "github:niri-wm/niri";
    noctalia.url = "github:noctalia-dev/noctalia/cachix";
    noctalia-v4.url = "github:noctalia-dev/noctalia/legacy-v4";
    luciole.url = "github:noctalia-dev/luciole/main";
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=v0.7.0";
    stylix.url = "github:danth/stylix";
    home-manager.url = "github:nix-community/home-manager/master";
    openclaw.url = "github:Scout-DJ/openclaw-nix";
    noctalia-greeter.url = "github:noctalia-dev/noctalia-greeter";
    lmstudio.url = "github:Daaboulex/lmstudio-nix";
    freesmlauncher.url = "github:FreesmTeam/FreesmLauncher";
    umbriel.url = "github:noctalia-dev/umbriel";
    flarial-launcher = {
      url = "path:./packages/flarial-launcher";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    ip-changer = {
      url = "path:./packages/ip-changer";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    prism-download-manager = {
      url = "path:./packages/prism-download-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, niri, stylix, nix-flatpak, home-manager, openclaw, lmstudio, freesmlauncher, umbriel, luciole, flarial-launcher, ip-changer, prism-download-manager, ...}@inputs: {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        ./hosts/nixos/configuration.nix
        umbriel.nixosModules.default
        nix-flatpak.nixosModules.nix-flatpak
        home-manager.nixosModules.home-manager
        stylix.nixosModules.stylix
        luciole.nixosModules.default

        {
          nixpkgs.overlays = [
            lmstudio.overlays.default
            niri.overlays.default
            flarial-launcher.overlays.default
            ip-changer.overlays.default
            prism-download-manager.overlays.default
          ];
        }

        {
          nix.settings = {
            substituters = [ 
              "https://cache.nixos-cuda.org"
              "https://noctalia.cachix.org"
              "https://umbriel.cachix.org"
              "https://niri-nix.cachix.org"
            ];

            trusted-public-keys = [
              "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
              "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
              "umbriel.cachix.org-1:JfNq/2yg2S6D6z4Z2dVSZrZlDPQTKtexB6GAVLD98nw="
              "niri-nix.cachix.org-1:SvFtqpDcf7Sm1SMJdby1/+Y+6f3Yt3/3PMcSTKPJNJ0="
            ];
          };
        }
      ];
    };
  };
}
