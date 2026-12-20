{ stdenv, fetchurl, lib }:
stdenv.mkDerivation rec {
  pname = "hp-charge-limit-rs";
  version = "0.6.3";

  src = fetchurl {
    url = "https://github.com/kralonur/hp-charge-limit-rs/releases/download/v${version}/hp-charge-limit-rs-v${version}-x86_64-unknown-linux-musl.tar.gz";
    hash = "sha256-bQw1P3dS47TR29hBfKN1mIajskfbEg6CWRbgnoxdDW0=";
  };

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 hp-charge-limit-rs $out/bin/hp-charge-limit-rs
    runHook postInstall
  '';

  meta = with lib; {
    description = "HP laptop battery charge limiter";
    homepage = "https://github.com/kralonur/hp-charge-limit-rs";
    license = licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "hp-charge-limit-rs";
  };
}
