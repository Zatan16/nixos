{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  # Native libraries the .NET/Avalonia runtime and SkiaSharp dlopen or link
  fontconfig,
  freetype,
  icu,
  krb5,
  openssl,
  zlib,
  libGL,
  libice,
  libsm,
  libx11,
  libxcb,
  libxcursor,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  libunwind,
  # xodus-cli (Microsoft sign-in and Minecraft downloads) is a WebKitGTK app
  # that is downloaded at runtime, so it cannot be patched by autoPatchelf.
  # These are put on LD_LIBRARY_PATH by the wrapper instead.
  at-spi2-core,
  cairo,
  dbus,
  gdk-pixbuf,
  glib,
  glib-networking,
  gsettings-desktop-schemas,
  gtk3,
  harfbuzz,
  fribidi,
  libsoup_3,
  pango,
  pixman,
  webkitgtk_4_1,
  # Command line tools the launcher shells out to while installing/launching
  bash,
  coreutils,
  curl,
  gnutar,
  gnused,
  gzip,
  python3,
  steam-run-free,
  util-linux,
  wget,
  xdg-utils,
  xprop,
  xwininfo,
  zstd,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "flarial-launcher";
  version = "2026.11.2.347";

  # Upstream ships a signed, self-contained .NET 10 build. The URL is
  # unversioned, so the hash pins the exact release.
  src = fetchurl {
    url = "https://cdn.flarial.xyz/launcher/linux/Flarial.Launcher.Linux.tar.zst";
    hash = "sha256-DS1iaPX9+tXeL5tYwLFu+NoRHTFDOn0XOCHUSDnqqBo=";
  };

  strictDeps = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    python3
    zstd
  ];

  buildInputs = [
    fontconfig
    (lib.getLib stdenv.cc.cc)
  ];

  # Loaded with dlopen by the .NET runtime / Avalonia / SkiaSharp rather than
  # recorded in DT_NEEDED.
  runtimeDependencies = [
    (lib.getLib freetype)
    (lib.getLib icu)
    (lib.getLib krb5)
    (lib.getLib openssl)
    (lib.getLib zlib)
    libGL
    libice
    libsm
    libx11
    libxcb
    libxcursor
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxrandr
    libxrender
  ];

  # The executable is a single-file .NET bundle: stripping the apphost
  # corrupts the embedded assemblies.
  dontStrip = true;
  dontConfigure = true;
  dontBuild = true;

  unpackPhase = ''
    runHook preUnpack
    tar --zstd -xf "$src"
    runHook postUnpack
  '';

  sourceRoot = "Flarial.Launcher";

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec/flarial-launcher
    cp -r . $out/libexec/flarial-launcher/
    chmod +x $out/libexec/flarial-launcher/Flarial.Launcher

    # The bundle embeds launch-wrapper.sh with a #!/bin/bash shebang and writes
    # it at runtime; xodus-cli then execs it. NixOS has no /bin/bash (only
    # /bin/sh, which is bash), so the launch would fail with
    # "chain exited, no game process". Rewrite the shebang in place.
    python3 ${./patch-wrapper-shebang.py} $out/libexec/flarial-launcher/Flarial.Launcher

    # umu-launcher starts pressure-vessel, which needs an FHS root with
    # /etc/ld.so.cache. NixOS has no system-wide cache, so the launcher is
    # started through steam-run (see engine-patch.sh). Everything (launcher,
    # umu, game, injector) then lives in one namespace and shares /tmp, which
    # Wine needs so the injector can find the game's wineserver. The shim is
    # named python3 because that is how the embedded launch wrapper starts umu.
    install -d $out/libexec/flarial-launcher/shims
    substitute ${./python3-shim.sh} $out/libexec/flarial-launcher/shims/python3 \
      --replace-fail '@PYTHON3@' '${python3}/bin/python3'
    chmod +x $out/libexec/flarial-launcher/shims/python3

    # niri's xwayland-satellite has no _NET_CLIENT_LIST, so the launcher's
    # stale-game watchdog thinks the game never showed a window and kills it
    # 60 s after start. This shim answers that one query from the root window's
    # children and passes everything else to the real xprop.
    substitute ${./xprop-shim.sh} $out/libexec/flarial-launcher/shims/xprop \
      --replace-fail '@XPROP@' '${xprop}/bin/xprop' \
      --replace-fail '@XWININFO@' '${xwininfo}/bin/xwininfo' \
      --replace-fail '@SED@' '${gnused}/bin/sed'
    chmod +x $out/libexec/flarial-launcher/shims/xprop

    mkdir -p $out/bin

    # The launcher installs Wine/Proton and the game into
    # $XDG_DATA_HOME/Flarial/Linux at runtime. Its self-updater only activates
    # when the executable lives in that managed layout, so a store install is
    # never modified behind Nix's back.
    makeWrapper $out/libexec/flarial-launcher/Flarial.Launcher $out/bin/.flarial-launcher-wrapped \
      --prefix PATH : $out/libexec/flarial-launcher/shims:${
        lib.makeBinPath [
          bash
          coreutils
          curl
          gnutar
          gzip
          openssl
          python3
          util-linux
          wget
          xdg-utils
          xprop
          zstd
        ]
      } \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          at-spi2-core
          cairo
          dbus
          gdk-pixbuf
          glib
          glib-networking
          gtk3
          harfbuzz
          fribidi
          libsoup_3
          libunwind
          pango
          pixman
          webkitgtk_4_1
        ]
      } \
      --set GIO_EXTRA_MODULES ${glib-networking}/lib/gio/modules \
      --prefix XDG_DATA_DIRS : ${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}:${gtk3}/share/gsettings-schemas/${gtk3.name}

    # 2026.11.2.347 pins GDK-Proton-xuser native20. Its xgameruntime.dll
    # rejects Minecraft builds that ask for Gaming Services 7849, and the game
    # exits before opening a window. This pre-launch step patches the engine's
    # xgameruntime.dll in the user's data dir (and applies Flarial's
    # certificate fix for engines the launcher has not patched yet). See
    # engine-patch.sh and patch-engine.py.
    substitute ${./engine-patch.sh} $out/bin/flarial-launcher \
      --replace-fail '@PATH@' '${
        lib.makeBinPath [
          coreutils
          python3
        ]
      }' \
      --replace-fail '@PYTHON3@' '${python3}/bin/python3' \
      --replace-fail '@PATCH_ENGINE@' '${./patch-engine.py}' \
      --replace-fail '@STEAM_RUN@' '${steam-run-free}/bin/steam-run' \
      --replace-fail '@WRAPPED@' "$out/bin/.flarial-launcher-wrapped"
    chmod +x $out/bin/flarial-launcher

    install -Dm644 ${./flarial-launcher.desktop} $out/share/applications/flarial-launcher.desktop
    install -Dm644 flarial-launcher.png $out/share/icons/hicolor/256x256/apps/flarial-launcher.png

    runHook postInstall
  '';

  meta = {
    description = "Flarial Minecraft Bedrock client launcher for Linux";
    homepage = "https://flarial.xyz";
    downloadPage = "https://flarial.xyz/download";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [
      lib.sourceTypes.binaryBytecode
      lib.sourceTypes.binaryNativeCode
    ];
    mainProgram = "flarial-launcher";
    platforms = [ "x86_64-linux" ];
  };
})
