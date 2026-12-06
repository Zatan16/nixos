#!/usr/bin/env bash
# Bump package.nix to the latest signed Flarial Linux release.
#
#   ./update.sh          # rewrite version + hash
#   ./update.sh --build  # ...and build the result
set -euo pipefail
cd "$(dirname "$0")"

manifest=$(curl -fsSL https://cdn.flarial.xyz/launcher/linux/Flarial.Launcher.Linux.json)
version=$(jq -r '.version' <<<"$manifest")
sha256=$(jq -r '.sha256' <<<"$manifest")
hash=$(nix hash convert --to sri --hash-algo sha256 "$sha256")

echo "version: $version"
echo "hash:    $hash"

sed -i -E \
  -e "s/^  version = \"[^\"]+\";/  version = \"$version\";/" \
  -e "s|^    hash = \"sha256-[^\"]+\";|    hash = \"$hash\";|" \
  package.nix

if [[ "${1:-}" == "--build" ]]; then
  nix build .# --no-link --print-out-paths
fi
