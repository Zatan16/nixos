#!/usr/bin/env bash
# Bump package.nix to the latest commit on main.
#
#   ./update.sh          # rewrite version, rev and source hash
#   ./update.sh --build  # ...and build the result
#
# Upstream has no tags or releases, so the newest commit on main is the
# tracking point; the version is unstable-<commit date>.
#
# Needs: curl, jq, nix.
set -euo pipefail
cd "$(dirname "$0")"

repo=Anon4You/Ip-Changer

commit=$(curl -fsSL "https://api.github.com/repos/$repo/commits/main")
rev=$(jq -r '.sha' <<<"$commit")
version="unstable-$(jq -r '.commit.committer.date[0:10]' <<<"$commit")"

if [[ -z "$rev" || "$rev" == "null" ]]; then
  echo "update.sh: could not resolve the latest commit" >&2
  exit 1
fi

hash=$(nix store prefetch-file --unpack --json \
  "https://github.com/$repo/archive/$rev.tar.gz" | jq -r '.hash')

echo "version: $version"
echo "rev:     $rev"
echo "hash:    $hash"

sed -i -E \
  -e "s/^  version = \"[^\"]+\";/  version = \"$version\";/" \
  -e "s/^  rev = \"[a-f0-9]+\";/  rev = \"$rev\";/" \
  -e "s|^    hash = \"sha256-[^\"]+\";|    hash = \"$hash\";|" \
  package.nix

if [[ "${1:-}" == "--build" ]]; then
  nix build .# --no-link --print-out-paths
fi
