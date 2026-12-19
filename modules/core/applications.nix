{ pkgs, ... }:

{
  # imports = [ ./gnome-keyring.nix ./flatpak.nix ./file-manager.nix ];

  environment.systemPackages = with pkgs; [
    git
    gh
    vivaldi
    vivaldi-ffmpeg-codecs
    android-tools
    sshfs
    glib
    scrcpy
    baobab
    flarial-launcher
    opencode
    openclaw
  ];

  nixpkgs.config.permittedInsecurePackages = [
    "openclaw-2026.10.5"
  ];

  programs.steam.enable = true;
  programs.gpu-screen-recorder.enable = true;
  programs.kdeconnect.enable = true;

  environment.shellAliases = {
    gparted = "sudo -E gparted";
  };
}