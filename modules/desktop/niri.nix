{ pkgs, ...}:

{
  programs.niri.enable = true;
  programs.niri.package = pkgs.niri-unstable;

  services.displayManager.defaultSession = "niri";

  services.noctalia = {
    enable = true;
    v5 = true;
    # v4 = true;
  };
}