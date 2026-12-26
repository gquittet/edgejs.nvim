#!/bin/sh
set -eu

if [ "$#" -ne 1 ] || ! printf '%s' "$1" | jq -Res 'test("^v[0-9]+\\.[0-9]+\\.[0-9]+\\z")' >/dev/null; then
  echo "Usage: $0 vMAJOR.MINOR.PATCH" >&2
  exit 1
fi

cd "$(dirname "$0")/../lua/edgejs"
release=$(curl --disable --fail --silent --show-error --max-time 30 \
  "https://api.github.com/repos/gquittet/tree-sitter-edge/releases/tags/$1")

tmp=$(mktemp parser.lua.XXXXXX)
trap 'rm -f "$tmp"' EXIT
printf '%s' "$release" | jq -er --arg tag "$1" '
  if .tag_name != $tag or .draft != false or .immutable != true then
    error("Expected a published immutable release for " + $tag)
  else . end |
  "return {",
  "  version = \"\($tag)\",",
  "  checksums = {",
  (
    ("linux", "macos", "windows") as $os |
    "edge-\($os)-\("arm64", "x64").so" as $name |
    [.assets[] | select(.name == $name) | .digest] |
    if length != 1 or (.[0] | type) != "string" or (.[0] | test("^sha256:[0-9a-f]{64}\\z") | not) then
      error("Expected one SHA-256 digest for " + $name)
    else
      "    [\"\($name)\"] = \"\(.[0][7:])\","
    end
  ),
  "  },",
  "}"
' > "$tmp"
chmod 644 "$tmp"
mv "$tmp" parser.lua
