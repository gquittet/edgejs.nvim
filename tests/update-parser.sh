#!/bin/sh
set -eu

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/scripts" "$tmp/lua/edgejs"
cp scripts/update-parser.sh "$tmp/scripts/"
cd "$tmp"
export PATH="$PWD:$PATH" RELEASE="$PWD/release.json"
printf '%s\n' '#!/bin/sh' 'cat "$RELEASE"' > curl
chmod +x curl

jq -n '{
  tag_name: "v1.2.3", draft: false, immutable: true,
  assets: [
    "edge-\("windows", "linux", "macos")-\("x64", "arm64").so" |
    {name: ., digest: ("sha256:" + ("a" * 64))}
  ]
}' > "$RELEASE"

target=lua/edgejs/parser.lua
scripts/update-parser.sh v1.2.3
cp "$target" expected
grep -q 'version = "v1.2.3"' expected
[ "$(grep -c ' = "a\{64\}"' expected)" -eq 6 ]
cp "$RELEASE" original.json
jq '.assets |= reverse' original.json > "$RELEASE"
scripts/update-parser.sh v1.2.3
cmp expected "$target"

for change in '.immutable = false' '.draft = true' 'del(.assets[0])' \
  '.assets += [.assets[0]]' '.assets[0].digest = "sha256:bad"' '.tag_name = "v1.2.4"'
do
  jq "$change" original.json > "$RELEASE"
  if scripts/update-parser.sh v1.2.3 2>/dev/null; then
    echo "Unexpected success for $change" >&2
    exit 1
  fi
  cmp expected "$target"
done
