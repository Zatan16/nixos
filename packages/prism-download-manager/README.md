# Prism Download Manager (Nix)

Nix packaging for [Prism](https://github.com/FortoGraphy/prism-download-manager),
a fast multi-connection download manager built with Tauri.

## Usage

```bash
# Run it without installing
nix run github:Zayaan/prism-download-manager-nix

# Build and install into your profile
nix profile install .#
```

Or as a flake input:

```nix
{
  inputs.prism.url = "github:Zayaan/prism-download-manager-nix";

  # NixOS / home-manager
  environment.systemPackages = [ inputs.prism.packages.${pkgs.system}.default ];
}
```

An overlay is exported as `overlays.default`, adding `pkgs.prism`.

## What gets installed

| Path | Purpose |
| --- | --- |
| `bin/prism` | The desktop app (wrapped with GSettings/GTK and `ffmpeg` on `PATH`) |
| `bin/prism-native-host` | Browser native-messaging bridge (symlink into `libexec`) |
| `lib/Prism/extension/{chromium,firefox}` | Unpacked browser extensions bundled by Tauri |
| `share/applications/dev.prism.manager.desktop` | Desktop entry + magnet/torrent MIME handlers |
| `etc/{chromium,opt/chrome}/native-messaging-hosts/` | Chromium/Chrome host manifests |
| `lib/mozilla/native-messaging-hosts/` | Firefox host manifest |

`ffmpeg` is wrapped into the app's `PATH`; Prism uses it for MP4/MP3 extraction
from streaming sites. Without it Prism would try to download its own build at
first use, which does not work in the Nix store.

## Browser extension

The app can register the native-messaging host itself (Settings → Browser
integration → Register). To wire it up declaratively with home-manager:

```nix
{
  home.packages = [ inputs.prism.packages.${pkgs.system}.default ];

  programs.chromium.nativeMessagingHosts =
    [ inputs.prism.packages.${pkgs.system}.default ];
  programs.firefox.nativeMessagingHosts =
    [ inputs.prism.packages.${pkgs.system}.default ];
}
```

Then load the unpacked extension from
`~/.nix-profile/lib/Prism/extension/chromium` (or the Firefox build in the same
directory), or install it from the Chrome Web Store / addons.mozilla.org.

## Notes

- The app is built from source; the frontend (`app/`) is `vite`-built and
  embedded in the binary, the extension builds are installed as Tauri resources.
- npm dependencies are resolved from the lockfiles with `importNpmLock`, Rust
  dependencies from `Cargo.lock`, so builds are fully offline and reproducible.
- Updates: run `./update.sh` (requires `curl` and `jq`), then `nix build`.
