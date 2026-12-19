{ pkgs, ... }:

{
  fonts.packages = with pkgs; [
    cozette
    noto-fonts
    nerd-fonts.noto
    hermit
    vista-fonts
  ];

  fonts.fontconfig = {
    enable = true;
    allowBitmaps = true;
  };
}