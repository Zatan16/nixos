{ pkgs, ... }:

{
  fonts.packages = with pkgs; [
    cozette
    noto-fonts
    nerd-fonts.noto
    hermit
  ];

  fonts.fontconfig = {
    enable = true;
    allowBitmaps = true;
  };
}