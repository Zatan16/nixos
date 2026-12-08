# ip-changer-nix

Nix package for [`Anon4You/Ip-Changer`](https://github.com/Anon4You/Ip-Changer), a
Bash tool that rotates your public IP by running five local Tor instances and
asking each one for a fresh circuit. This is an unofficial packaging repository;
it is not affiliated with upstream.

Upstream ships no tags or releases, so the derivation pins the latest commit on
`main` (`0c99b5ab`, 2025-08-19) and versions it as `unstable-2025-08-19`.

## How the derivation works

The program is pure shell, so the package installs the Linux script instead of
building anything:

- `ip-changer-linux.sh` is installed read-only under `$out/share/ip-changer/`.
- Upstream hard-codes `IPCHANGER="/usr/share/ip-changer"` and creates its Tor data
  directories there. `/usr` does not exist on NixOS and the store is read-only, so
  the path is rewritten to
  `${IPCHANGER_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/ip-changer}`.
  Set `IPCHANGER_DATA_DIR` to move the state, for example to a tmpfs.
- Upstream starts with `pkill tor`, which would also terminate an unrelated Tor
  (a system service or another SOCKS proxy you run). The package scopes it to
  `$IPCHANGER/.tor_multi`, the directory holding only this tool's instances.
- `$out/bin/ip-changer` is a `makeWrapper` wrapper that runs the script through
  Nix's `bash` (the upstream shebang is `#!/bin/bash`, which does not exist on
  NixOS) and puts `tor`, `netcat-openbsd`, `curl` and `procps` on `PATH`.

Runtime behaviour, unchanged from upstream:

- Tor instances listen on SOCKS5 `127.0.0.1:9050`–`9090` and control ports
  `9051`–`9091`.
- Every rotation sends `SIGNAL NEWNYM` to all five control ports, then reads the
  exit IP from `api64.ipify.org` through `127.0.0.1:9050`.
- Control ports are configured with `CookieAuthentication 0`, i.e. any local
  program can reconfigure these Tor instances. They are bound to loopback, but
  do not treat them as isolated from other local users/processes.

The Termux variant (`ip-changer.sh`) is not installed: it depends on `$PREFIX`
and `privoxy` and is not meaningful outside Android.

## Usage

```sh
nix-build default.nix --no-out-link   # classic entry point
nix build .#                          # flake
nix run . -- -r 15                    # rotate every 15s (default 10, min 5)
nix profile install .#ip-changer
```

Then run `ip-changer` or `ip-changer -h`. The first start needs a while: Tor has
to bootstrap before the first exit IP appears. Stop it with `Ctrl+C`; the
foreground process group takes the five Tor instances down with it.

## Flake input and overlay

```nix
{
  inputs.ip-changer-nix.url = "github:Zayaan/ip-changer-nix";

  # NixOS configuration
  nixpkgs.overlays = [ inputs.ip-changer-nix.overlays.default ];
}
```

The overlay exposes `pkgs.ip-changer`. The flake's own packages are built from
`nixos-26.05`; an overlay used from a NixOS configuration follows the host's
nixpkgs instance.

## Requirements

- Linux, `x86_64` or `aarch64`.
- Outbound access to the Tor network (relays/directory authorities on the usual
  ports). Without it the tool starts but keeps printing
  `[!] Failed to get new IP. Retrying...`.
- Free local ports 9050–9090 and 9051–9091.
- No root. Everything runs as the invoking user, out of the state directory.

## Updating

```sh
./update.sh          # resolve the latest commit on main, rewrite version/rev/hash
./update.sh --build  # ...and build it
```

`update.sh` needs `curl`, `jq` and `nix`. It is idempotent: running it when the
pin is already current rewrites the same values.

## Files

| File | Purpose |
| --- | --- |
| `package.nix` | callPackage derivation (source pin, patching, wrapper, meta) |
| `default.nix` | `nix-build` entry point |
| `flake.nix` | `packages.<system>.{ip-changer,default}` and `overlays.default` |
| `flake.lock` | pinned `nixos-26.05` input |
| `update.sh` | bump version/rev/source hash |
| `README.md` | this file |

## Licence

The packaging expression is distributed under the same BSD-3-Clause terms as
upstream. Upstream `Anon4You/Ip-Changer` is BSD-3-Clause
(`lib.licenses.bsd3`); its `LICENSE` is installed at
`$out/share/licenses/ip-changer/LICENSE`.
