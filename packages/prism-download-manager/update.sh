#!/usr/bin/env bash
# Bump package.nix to the latest commit of prism-download-manager's main branch.
set -euo pipefail
cd "$(dirname "$0")"

repo="FortoGraphy/prism-download-manager"

rev="$(curl -fsSL "https://api.github.com/repos/${repo}/commits/main" | jq -r .sha)"
version="$(curl -fsSL "https://raw.githubusercontent.com/${repo}/${rev}/Cargo.toml" \
  | sed -n 's/^version = "\(.*\)"/\1/p' | head -n1)"
hash="$(nix-prefetch-url --unpack "https://github.com/${repo}/archive/${rev}.tar.gz" \
  | tail -n1 | xargs nix hash convert --hash-algo sha256 --to sri)"

sed -i \
  -e "s|version = \"[^\"]*\";|version = \"${version}\";|" \
  -e "s|rev = \"[0-9a-f]*\";|rev = \"${rev}\";|" \
  -e "s|hash = \"sha256-[^\"]*\";|hash = \"${hash}\";|" \
  package.nix

echo "prism ${version} @ ${rev}"
echo "hash: ${hash}"
