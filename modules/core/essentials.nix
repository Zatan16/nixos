{ config, pkgs, ... }:

{
  # imports = [ ./python.nix ];

  # Ensure background hardware services are enabled
  services.upower.enable = true;     # Enables battery & power tracking for status bars
  hardware.bluetooth.enable = true;  # Enables bluetooth
  programs.xwayland.enable = true;   # Enables X11 support on Walyand
  hardware.uinput.enable = true;     # Enables applications to create virtual input devices


  # For totem
  services.gnome.tinysparql.enable = true;
  services.gnome.localsearch.enable = true;

  programs.umbriel.enable = true;

  # To run non-nix dependencies
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc
      zlib
    ];
  };

  environment.systemPackages = (with pkgs; [
    # Hardware identification
    pciutils
    usbutils
    lshw
    lm_sensors
    libinput
    brightnessctl
    playerctl
    acpi
    btop
    nvtopPackages.full
    fastfetch
    sysstat
    wl-clipboard
    dotool
    wtype
    gcc
    xwayland-satellite
    nodejs_22
    smartmontools
    pulseaudio
    qrencode
    blueman
    tree
    psmisc
    libnotify # notify-send
    evtest
    qpdf
    img2pdf
    ocrmypdf
    ghostscript_headless
    poppler-utils
    file

    (python3.withPackages (ps: with ps; [
      syncedlyrics
    ]))

    # Themes
    bibata-cursors
    papirus-icon-theme
    gruvbox-plus-icons
    gnome-themes-extra
    adw-gtk3
  ]) ++ [
    config.boot.kernelPackages.turbostat
  ];
}