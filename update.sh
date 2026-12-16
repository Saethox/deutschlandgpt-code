#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq gnused nix
# Bump package.nix to the version that upstream's stable/latest.json serves,
# taking the SHA-256 of each target from that manifest.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
base=https://dgpt-assets-prod.nbg1.your-objectstorage.com/releases/cli
manifest=$(curl -fsSL "$base/stable/latest.json")

new=$(jq -r .version <<<"$manifest")
old=$(sed -n 's/^ *version = "\(.*\)";/\1/p' package.nix)
if [[ "$new" == "$old" ]]; then
  echo "deutschlandgpt-code is up to date at $old"
  exit 0
fi

sri() {
  local hex
  hex=$(jq -er --arg t "$1" '.targets[$t].sha256' <<<"$manifest") ||
    { echo "manifest for $new has no target $1" >&2; exit 1; }
  nix hash convert --hash-algo sha256 --to sri "$hex"
}

linux=$(sri linux-amd64)
darwin=$(sri darwin-universal)

sed -i \
  -e "s|version = \"$old\";|version = \"$new\";|" \
  -e "/target = \"linux-amd64\";/{n;s|hash = \".*\";|hash = \"$linux\";|}" \
  -e "/target = \"darwin-universal\";/{n;s|hash = \".*\";|hash = \"$darwin\";|}" \
  package.nix

echo "deutschlandgpt-code: $old -> $new"
if jq -e '.targets["linux-arm64"]' <<<"$manifest" >/dev/null; then
  echo "note: upstream now publishes linux-arm64; add it to package.nix" >&2
fi
