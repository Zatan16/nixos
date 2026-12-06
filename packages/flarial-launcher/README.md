# Flarial Launcher for NixOS / Nix

A Nix package for the [Flarial Launcher](https://flarial.xyz/download) — the
Linux launcher for the Flarial Minecraft Bedrock client. The launcher runs the
Windows Bedrock game through Wine/Proton and manages the runtime for you.

> Not affiliated with Mojang, Microsoft or Flarial. Minecraft is not included;
> you need a Microsoft account that owns Minecraft for Windows (Bedrock).

## Package

The upstream project publishes a signed, self-contained .NET 10 build
(`Flarial.Launcher.Linux.tar.zst`). This derivation packages that binary rather
than rebuilding the C# sources, because the launcher's native helpers are
shipped prebuilt and the release is what upstream tests and signs.

The install is fully in the Nix store, and all mutable state (Wine prefix,
downloaded game, logins) goes to `$XDG_DATA_HOME/Flarial/Linux` as usual. The
launcher's self-updater only activates when it runs from its own managed
layout, so a store install never tries to overwrite itself. To update, bump the
package (see below).

The flake pins nixpkgs to the revision used by the host (NixOS 27.05 at the
time of writing). Although the launcher is self-contained, it still loads the
host-side fontconfig and OpenGL/GLX libraries. Building against an older
nixpkgs (for example `nixos-26.05`) makes GLX initialisation fail; Avalonia then
falls back to its software renderer, which shows a blank lavender window and
spins a core at 100%. Keep this pin in sync with your system nixpkgs.

## Runtime fixes this package applies

The launcher is used unchanged, but three NixOS/runtime problems are handled by
the wrapper:

1. **FHS root for pressure-vessel.** umu-launcher starts Steam's
   pressure-vessel, which expects `/etc/ld.so.cache` and an FHS `/usr`. NixOS has
   neither. The whole launcher is started through `steam-run`, which provides
   that environment. The launcher, umu, the game and the injector all run in
   that one namespace, so they share `/tmp` — Wine keeps its wineserver socket
   in `/tmp/.wine-<uid>`, and without this the injector starts a second
   wineserver and cannot find Minecraft (`inject failed: ... stale Wine
   session?`).
2. **Embedded helper shebang.** `launch-wrapper.sh` inside the launcher starts
   with `#!/bin/bash`, which does not exist on NixOS. The package rewrites it to
   `#!/bin/sh` in place (same byte length, so the signed archive layout is not
   disturbed). Without it, launching fails before the game starts.
3. **Gaming Services version check.** Launcher `2026.11.2.347` pins the
   `wow64-archs-native20` GDK-Proton engine. Its `GDKC_InitAPI` rejects a game
   built against Gaming Services 7849 (`E_GAMERUNTIME_VERSION_MISMATCH`), so
   Minecraft exits with code 0 before opening a window. The wrapper patches one
   branch in the installed engine's `xgameruntime.dll` (`jbe` → `jmp` at
   `0x38B7`) and also applies Flarial's certificate fix. The patch is
   idempotent, and on a fresh install a background watcher patches the DLL as
   soon as the launcher finishes downloading it.
4. **Window tracking on niri.** The launcher's stale-instance watchdog uses
   `_NET_CLIENT_LIST` to check that the game still has an X11 window. niri's
   xwayland-satellite does not implement that property, so the launcher
   believed a healthy game had never opened a window and killed it exactly
   60 seconds after start. An `xprop` shim on the launcher's `PATH` synthesizes
   the list from the root window's children (and defers to the real property
   on normal X11 sessions).

## Existing installations

The launcher keeps all mutable state in `$XDG_DATA_HOME/Flarial` (default
`~/.local/share/Flarial`): the Wine prefix, downloaded game, Microsoft
credentials and launcher settings. This package uses the same paths as the
official installer and the older FHS wrapper, so an existing install is reused
automatically — no migration and no re-login.

Run this as your normal user to verify what the package sees:

```sh
./result/bin/flarial-launcher --selftest-xodus
```

It prints `IsLoggedIn=True` and `IsInstalled(<version>)=True` when your account
and game are found. Do **not** run the launcher with `sudo`, `env -i`, or a
modified `HOME`/`XDG_DATA_HOME`: that creates a fresh profile at the other path
and the launcher will ask you to sign in and download Minecraft again.

## Usage

Build and run directly:

```sh
nix-build default.nix
./result/bin/flarial-launcher
```

or with the flake:

```sh
nix build .#
./result/bin/flarial-launcher
```

Install into your profile:

```sh
nix profile install .#flarial-launcher
```

### Flake input + overlay

```nix
{
  inputs.flarial-launcher.url = "path:/home/zayaan/flarial-launcher-nix";
  # Build against the same nixpkgs as the system, so the host GLX and
  # fontconfig libraries match the ones baked into the package.
  inputs.flarial-launcher.inputs.nixpkgs.follows = "nixpkgs";

  outputs = { nixpkgs, flarial-launcher, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      modules = [
        { nixpkgs.overlays = [ flarial-launcher.overlays.default ]; }
        ({ pkgs, ... }: {
          environment.systemPackages = [ pkgs.flarial-launcher ];
        })
      ];
    };
  };
}
```

The package installs `bin/flarial-launcher`, a desktop entry and the icon, so
it shows up in the application menu.

### Requirements

- x86_64 Linux with working Vulkan drivers
- X11 or XWayland desktop session
- Microsoft account owning Minecraft for Windows (Bedrock)
- A few GB free for the Wine/Proton runtime plus the game on first launch

The wrapper runs the launcher under `steam-run` and puts `python3`, `zstd`,
`openssl`, `tar`, `gzip`, `bash`, `script`, `setsid`, `stty`, `curl`, `wget`,
`xdg-open` and `xprop` on `PATH`, so the launcher's dependency check passes on
NixOS without installing anything imperatively. It also puts WebKitGTK, GTK3,
`glib-networking` and the GSettings schemas on the library/data path: Microsoft
sign-in and game downloads are performed by the `xodus-cli` helper, which the
launcher fetches at runtime and which is a WebKitGTK application. GPU drivers
and `secret-tool` (optional keyring storage) still come from your system
configuration.

## Troubleshooting

### Blank lavender window and one core at 100%

The launcher is running, but Avalonia fell back to its software renderer
because GLX could not initialise. This is almost always a nixpkgs mismatch:
the package was built against a different nixpkgs than the host uses for its
GPU driver and fontconfig.

Fix it by matching the pins:

- Standalone flake: change `nixpkgs.url` in `flake.nix` to the revision your
  system uses (for a flake-based NixOS, read it from
  `nix eval --raw --impure --expr '(builtins.getFlake (toString /etc/nixos)).inputs.nixpkgs.rev'`),
  then run `nix flake update` and `nix build .#`.
- As a flake input: use
  `inputs.flarial-launcher.inputs.nixpkgs.follows = "nixpkgs";` as shown above.

The same mismatch produces the `Fontconfig warning: ... invalid constant`
noise: the bundled fontconfig is too old to parse the host's
`/etc/fonts/conf.d`.

### "Finish Linux setup" dialog

Run `result/bin/flarial-launcher`, not the raw binary inside
`result/libexec`. The wrapper puts `openssl`, `xprop`, `script`, `setsid`,
`stty` and the other tools the launcher checks for on `PATH`, so the
dependency check passes without changing the immutable system.

### Sign-in window does not open, or `libwebkit2gtk-4.1.so.0` is missing

Microsoft sign-in and game downloads use the `xodus-cli` helper, which is a
WebKitGTK program. Run the wrapper (`result/bin/flarial-launcher`), not the raw
binary in `result/libexec`. The current package provides WebKitGTK, GTK3,
`glib-networking` and the GSettings schemas; an older build of this package did
not, so rebuilding from the current flake fixes:

```text
xodus-cli: error while loading shared libraries: libwebkit2gtk-4.1.so.0
```

### Minecraft closes immediately, no window opens

Check `$XDG_DATA_HOME/Flarial/Linux/logs/steam-default.log` for
`Target Gaming Services Version: 7849` and `Bootstrapper initialization
failed`. That is the native20 GDK engine refusing the current game. The package
patches this automatically; if you replaced or reinstalled the engine, run the
launcher once more (the patch is applied before it starts) and check
`logs/engine-patch.log`.

### Game closes by itself after about a minute

If `logs/launch.log` shows `game pid … outlived its window by 5 s: cleaning up
the stale instance`, the launcher's watchdog did not see the game window. On
niri this happens because xwayland-satellite has no `_NET_CLIENT_LIST`. The
package ships an `xprop` shim that answers that query from the root window's
children, so this should not happen; make sure you run
`result/bin/flarial-launcher` (or the installed `flarial-launcher`), not the
raw binary in `libexec`.

### `inject failed: ... stale Wine session?`

The injector could not see the game's wineserver. The package avoids this by
running the entire launcher under one `steam-run` namespace. Do not start
`umu-run` or the game separately from the launcher, and do not run the launcher
through another sandbox that keeps a private `/tmp`.

## Updating

The download URL is unversioned, so the hash pins the release. To bump:

```sh
nix-shell -p curl jq nix --run ./update.sh
# or, with those already available:
./update.sh --build
```

`update.sh` reads the signed manifest at
`https://cdn.flarial.xyz/launcher/linux/Flarial.Launcher.Linux.json`, rewrites
`version` and `hash` in `package.nix`, and optionally builds the result.

## Files

| File | Purpose |
| --- | --- |
| `package.nix` | The derivation |
| `default.nix` | `nix-build` entry point |
| `flake.nix` | Flake package + overlay |
| `flake.lock` | Pinned nixpkgs input (keep in sync with the host) |
| `flarial-launcher.desktop` | Desktop entry (`Exec=flarial-launcher`) |
| `engine-patch.sh` | Pre-launch engine patch + `steam-run` bootstrap |
| `patch-engine.py` | xgameruntime certificate / Gaming Services fix |
| `patch-wrapper-shebang.py` | Replaces the embedded `/bin/bash` shebang |
| `python3-shim.sh` | `python3` on the launcher's `PATH` |
| `xprop-shim.sh` | Synthesizes `_NET_CLIENT_LIST` on niri/XWayland |
| `update.sh` | Version/hash bump helper |

## License

The Flarial Launcher is GPL-3.0-only. This packaging expression is provided
under the same terms. Minecraft and the Flarial client DLL are not distributed
here.
