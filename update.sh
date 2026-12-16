#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq gnused openssl xxd nix
# Bump package.nix to the version that upstream's stable/latest.json serves.
#
# Every tarball is downloaded and checked against upstream's ed25519 release
# signature with the key in keys/release.pem (the key that upstream's binary
# itself embeds). The hash written to package.nix is computed from the verified
# file, not taken from the manifest.
#
# Exit status is non-zero on any failure, including a downgrade. In GitHub
# Actions it writes updated, old, new and unknown_targets to $GITHUB_OUTPUT.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
base=https://dgpt-assets-prod.nbg1.your-objectstorage.com/releases/cli
key=keys/release.pem
# Targets package.nix uses; windows-amd64 is published but not packaged.
targets=(linux-amd64 darwin-universal)
ignored=(windows-amd64)

output() {
  if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    printf '%s=%s\n' "$1" "$2" >>"$GITHUB_OUTPUT"
  fi
}

manifest=$(curl -fsSL "$base/stable/latest.json")
new=$(jq -er .version <<<"$manifest")
old=$(sed -n 's/^ *version = "\(.*\)";/\1/p' package.nix)
[[ -n "$old" ]] || { echo "cannot read the version from package.nix" >&2; exit 1; }

# Targets upstream publishes that this package neither uses nor ignores.
unknown=$(jq -r --args '.targets | keys[] | select(IN($ARGS.positional[]) | not)' \
  "${targets[@]}" "${ignored[@]}" <<<"$manifest" | paste -sd ' ' -)
output unknown_targets "$unknown"
if [[ -n "$unknown" ]]; then
  echo "warning: upstream publishes targets not in package.nix: $unknown" >&2
fi

output old "$old"
output new "$new"
if [[ "$new" == "$old" ]]; then
  echo "deutschlandgpt-code is up to date at $old"
  output updated false
  exit 0
fi
if [[ "$(printf '%s\n%s\n' "$old" "$new" | sort -V | tail -n 1)" != "$new" ]]; then
  echo "upstream serves $new, older than $old in package.nix: refusing to downgrade" >&2
  exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

declare -A sri
for t in "${targets[@]}"; do
  url=$(jq -er --arg t "$t" '.targets[$t].url' <<<"$manifest") ||
    { echo "manifest for $new has no target $t" >&2; exit 1; }
  expected_url="$base/v$new/deutschlandgpt-code-$t.tar.gz"
  [[ "$url" == "$expected_url" ]] ||
    { echo "$t: manifest URL $url is not $expected_url, which package.nix builds" >&2; exit 1; }

  curl -fsSL "$url" -o "$tmp/$t.tar.gz"
  jq -er --arg t "$t" '.targets[$t].signature | select(.kind == "ed25519") | .value' \
    <<<"$manifest" | xxd -r -p >"$tmp/$t.sig"
  [[ -s "$tmp/$t.sig" ]] || { echo "$t: no ed25519 signature in the manifest" >&2; exit 1; }
  openssl pkeyutl -verify -pubin -inkey "$key" -rawin \
    -in "$tmp/$t.tar.gz" -sigfile "$tmp/$t.sig" >/dev/null ||
    { echo "$t: signature does not verify with $key" >&2; exit 1; }

  hex=$(sha256sum "$tmp/$t.tar.gz" | cut -d' ' -f1)
  [[ "$hex" == "$(jq -r --arg t "$t" '.targets[$t].sha256' <<<"$manifest")" ]] ||
    { echo "$t: SHA-256 of the download differs from the manifest" >&2; exit 1; }
  sri[$t]=$(nix hash convert --hash-algo sha256 --to sri "$hex")
  echo "$t: signature verified"
done

sed -i \
  -e "s|version = \"$old\";|version = \"$new\";|" \
  -e "/target = \"linux-amd64\";/{n;s|hash = \".*\";|hash = \"${sri[linux-amd64]}\";|}" \
  -e "/target = \"darwin-universal\";/{n;s|hash = \".*\";|hash = \"${sri[darwin-universal]}\";|}" \
  package.nix

echo "deutschlandgpt-code: $old -> $new"
output updated true
