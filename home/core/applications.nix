{ pkgs, ... }:

{
  # imports = [ ./vscode.nix ./file-manager.nix ];

  home.packages = with pkgs; [
    vivaldi
    vivaldi-ffmpeg-codecs
    gedit
    vesktop # Discord
    evince # PDF Viewer
    viewnior  # Image Viewer
    cheese # Camera
    zenity
    totem # Video Player
    libqalculate # Calculator for calculator-plus Noctalia Plugin
    lmstudio
    spotify
    libreoffice
    prismlauncher
    nwg-look 
    anki texliveFull
    gparted-full
    powertop
    zed-editor
    mpv
    haruna
    celluloid
    vlc
    stirling-pdf-desktop
    rustdesk-flutter
    proton-vpn-cli
    rclone
    ip-changer
    prism
  ];
}