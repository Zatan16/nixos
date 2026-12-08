{
  lib,
  stdenv,
  fetchFromGitHub,
  bash,
  makeWrapper,
  tor,
  netcat-openbsd,
  curl,
  procps,
}:

let
  # Upstream publishes no tags or releases, so pin the latest commit on main
  # and derive a date-based version from it.
  version = "unstable-2025-08-19";
  rev = "0c99b5abae0b04f235636cacc0c5682d2817bd8c";

  src = fetchFromGitHub {
    owner = "Anon4You";
    repo = "Ip-Changer";
    inherit rev;
    hash = "sha256-RbfB5T8UgiN/c1ZI0yNHqRjoJr3FYkLi6V3TrZBmIEo=";
  };
in
stdenv.mkDerivation {
  pname = "ip-changer";
  inherit version src;

  nativeBuildInputs = [ makeWrapper ];

  # Everything is a shell script; there is nothing to compile.
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    # The Termux variant (ip-changer.sh) depends on $PREFIX and privoxy and is
    # not meaningful outside Android; only install the Linux script.
    install -Dm644 ip-changer-linux.sh $out/share/ip-changer/ip-changer-linux.sh
    install -Dm644 LICENSE $out/share/licenses/ip-changer/LICENSE

    # Upstream hard-codes /usr/share/ip-changer and writes the five Tor data
    # directories beneath it.  /usr does not exist on NixOS and the store is
    # read-only, so use a per-user state directory instead.  The environment
    # variable lets users relocate the state (e.g. to a tmpfs).
    substituteInPlace $out/share/ip-changer/ip-changer-linux.sh \
      --replace-fail 'IPCHANGER="/usr/share/ip-changer"' \
      'IPCHANGER="''${IPCHANGER_DATA_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/ip-changer}"'

    # Upstream's "pkill tor" would also kill an unrelated Tor the user runs
    # (a system service, another socks proxy).  Restrict it to the instances
    # this tool started, which all live under $IPCHANGER/.tor_multi.
    substituteInPlace $out/share/ip-changer/ip-changer-linux.sh \
      --replace-fail 'pkill tor' 'pkill -f "$IPCHANGER/.tor_multi" || true'

    runHook postInstall
  '';

  postFixup = ''
    # Run the script through bash explicitly: the upstream shebang is
    # #!/bin/bash, which does not exist on NixOS.
    makeWrapper ${bash}/bin/bash $out/bin/ip-changer \
      --add-flags "$out/share/ip-changer/ip-changer-linux.sh" \
      --prefix PATH : ${lib.makeBinPath [ tor netcat-openbsd curl procps ]}
  '';

  meta = {
    description = "Rotate your public IP through five local Tor SOCKS5 proxies";
    longDescription = ''
      Starts five Tor instances on SOCKS ports 9050-9090, switches every
      instance to a new circuit at a configurable interval, and prints the
      current exit IP.  Tor state is kept in
      ''${XDG_DATA_HOME:-$HOME/.local/share}/ip-changer (override with
      IPCHANGER_DATA_DIR).
    '';
    homepage = "https://github.com/Anon4You/Ip-Changer";
    downloadPage = "https://github.com/Anon4You/Ip-Changer/commits/main";
    license = lib.licenses.bsd3;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "ip-changer";
  };
}
