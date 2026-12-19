{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  importNpmLock,
  nodejs_24,
  wrapGAppsHook3,
  pkg-config,
  glib,
  gtk3,
  webkitgtk_4_1,
  libsoup_3,
  libayatana-appindicator,
  librsvg,
  openssl,
  sqlite,
  aws-lc,
  gsettings-desktop-schemas,
  hicolor-icon-theme,
  ffmpeg,
}:

let
  version = "1.3.3";
  rev = "7a413e581576d5ff87fc05fb6ac05c9824edbd7c";

  src = fetchFromGitHub {
    owner = "FortoGraphy";
    repo = "prism-download-manager";
    inherit rev;
    hash = "sha256-BUsylWWn5SjWlHWqdAwDYwAbtgAizo4YLlZYsH527m0=";
  };

  # package-lock.json is resolved offline into a plain node_modules tree, so
  # neither npm registry access nor a hand-maintained npmDepsHash is needed.
  appNodeModules = importNpmLock.buildNodeModules {
    npmRoot = "${src}/app";
    nodejs = nodejs_24;
  };

  extNodeModules = importNpmLock.buildNodeModules {
    npmRoot = "${src}/extension";
    nodejs = nodejs_24;
  };

  chromeExtensionId = "mmcdeiglkbfbicdjboocmhehodogilfl";
  firefoxExtensionId = "prism@prismdl.site";
in
rustPlatform.buildRustPackage {
  pname = "prism";
  inherit version src;

  cargoLock.lockFile = "${src}/Cargo.lock";

  nativeBuildInputs = [
    nodejs_24
    pkg-config
    wrapGAppsHook3
  ];

  buildInputs = [
    glib
    gtk3
    webkitgtk_4_1
    libsoup_3
    libayatana-appindicator
    librsvg
    openssl
    aws-lc
    sqlite
    gsettings-desktop-schemas
    hicolor-icon-theme
  ];

  # Only the desktop app and the browser native-messaging host are needed; the
  # test server and the fuzz targets are not part of the installed product.
  # `tauri/custom-protocol` is what embeds the frontend: without it tauri-build
  # compiles in dev mode and every window tries the Vite dev server on
  # localhost:1420. The tauri CLI passes this feature itself in `tauri build`.
  cargoBuildFlags = [
    "-p"
    "prism-app"
    "-p"
    "prism-native-host"
    "--features"
    "tauri/custom-protocol"
  ];

  doCheck = false;

  # The frontend is embedded in the binary by `tauri::generate_context!`, and
  # the extension builds are bundled as resources, so both must exist before
  # cargo compiles prism-app. `externalBin` also has to be present under the
  # target-triple name tauri-build expects, hence the early sidecar build.
  preBuild = ''
    export HOME="$TMPDIR"

    cp -r ${appNodeModules}/node_modules app/node_modules
    cp -r ${extNodeModules}/node_modules extension/node_modules
    chmod -R u+w app/node_modules extension/node_modules

    npm run build --prefix extension
    npm run build --prefix app

    host_triple="$(rustc -vV | sed -n 's/^host: //p')"
    cargo build --release --offline --target "$host_triple" -p prism-native-host
    mkdir -p app/src-tauri/binaries
    cp "target/$host_triple/release/prism-native-host" \
      "app/src-tauri/binaries/prism-native-host-$host_triple"
  '';

  installPhase = ''
    runHook preInstall

    host_triple="$(rustc -vV | sed -n 's/^host: //p')"
    target_dir="target/$host_triple/release"

    install -Dm755 "$target_dir/prism" $out/bin/prism
    install -Dm755 "$target_dir/prism-native-host" $out/libexec/prism-native-host

    # tauri::path::resource_dir() on Linux resolves to <exe dir>/../lib/<product
    # name>, i.e. $out/lib/Prism for $out/bin/prism.
    mkdir -p $out/lib/Prism/extension
    cp -r extension/build/chromium $out/lib/Prism/extension/chromium
    cp -r extension/build/firefox $out/lib/Prism/extension/firefox
    cp packaging/linux/README-extension.txt $out/lib/Prism/extension/README.txt

    install -Dm644 app/src-tauri/icons/32x32.png $out/share/icons/hicolor/32x32/apps/prism.png
    install -Dm644 app/src-tauri/icons/64x64.png $out/share/icons/hicolor/64x64/apps/prism.png
    install -Dm644 app/src-tauri/icons/128x128.png $out/share/icons/hicolor/128x128/apps/prism.png
    install -Dm644 app/src-tauri/icons/128x128@2x.png $out/share/icons/hicolor/256x256/apps/prism.png

    install -Dm644 ${./prism.desktop} $out/share/applications/dev.prism.manager.desktop

    # Native-messaging manifests. NixOS/home-manager browser modules pick these
    # up, and the app can also register itself at runtime from Settings.
    mkdir -p \
      $out/etc/opt/chrome/native-messaging-hosts \
      $out/etc/chromium/native-messaging-hosts \
      $out/lib/mozilla/native-messaging-hosts

    cat > $out/etc/opt/chrome/native-messaging-hosts/dev.prism.host.json <<EOF
    {
      "name": "dev.prism.host",
      "description": "Prism Download Manager native messaging host",
      "path": "$out/bin/prism-native-host",
      "type": "stdio",
      "allowed_origins": ["chrome-extension://${chromeExtensionId}/"]
    }
    EOF

    cp $out/etc/opt/chrome/native-messaging-hosts/dev.prism.host.json \
      $out/etc/chromium/native-messaging-hosts/dev.prism.host.json

    cat > $out/lib/mozilla/native-messaging-hosts/dev.prism.host.json <<EOF
    {
      "name": "dev.prism.host",
      "description": "Prism Download Manager native messaging host",
      "path": "$out/bin/prism-native-host",
      "type": "stdio",
      "allowed_extensions": ["${firefoxExtensionId}"]
    }
    EOF

    runHook postInstall
  '';

  postFixup = ''
    # Browsers and the app look for the host next to the main executable.
    ln -s ../libexec/prism-native-host $out/bin/prism-native-host
  '';

  # buildRustPackage ignores makeWrapperArgs here; wrapGAppsHook3 builds its
  # wrapper from gappsWrapperArgs, which preFixup can extend.
  preFixup = ''
    gappsWrapperArgs+=(
      --prefix PATH : ${lib.makeBinPath [ ffmpeg ]}
      # libappindicator-sys dlopen()s the tray library at runtime, so it is not
      # covered by the binary's DT_RUNPATH.
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libayatana-appindicator ]}
    )
  '';

  meta = {
    description = "Fast multi-connection download manager with browser integration";
    longDescription = ''
      Prism splits downloads into up to 32 parallel connections, resumes them
      across crashes and sleep, and integrates with Chrome, Firefox, Edge and
      other browsers through a native messaging host. It also supports video
      and audio downloads (with ffmpeg on PATH), BitTorrent/magnet links,
      queues, categories and a scheduler.
    '';
    homepage = "https://github.com/FortoGraphy/prism-download-manager";
    downloadPage = "https://github.com/FortoGraphy/prism-download-manager/releases";
    changelog = "https://github.com/FortoGraphy/prism-download-manager/releases/tag/v${version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "prism";
  };
}
