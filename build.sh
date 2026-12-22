#!/bin/bash
# Build one Cleanuparr package for ARM64 and x86-64:
#   1. download the Cleanuparr releases matching package/manifest's version
#      (checked against the SHA-256 that GitHub publishes for each asset),
#   2. compile the shared gateway (gateway-fygoos, pinned in src/go.mod),
#   3. pack with fnpack, then fix file modes (fnpack on Windows packs scripts
#      as 0666).
#   FNPACK=/path/to/fnpack ./build.sh   ->  dist/cleanuparr.fpk
set -e
cd "$(dirname "$0")"
FNPACK="${FNPACK:-fnpack}"
FNPACK="$(command -v "$FNPACK" || realpath "$FNPACK")"

CLEANUPARR_VERSION=2.11.4
PKG_VERSION="$(sed -n 's/^version=//p' package/manifest)"
[ "${PKG_VERSION%-*}" = "$CLEANUPARR_VERSION" ] \
  || { echo "manifest version $PKG_VERSION does not match Cleanuparr $CLEANUPARR_VERSION" >&2; exit 1; }
VERSION="$CLEANUPARR_VERSION"
CACHE=".cache/$VERSION"
mkdir -p "$CACHE" dist

[ -f "$CACHE/release.json" ] || curl -fsSL \
  "https://api.github.com/repos/Cleanuparr/Cleanuparr/releases/tags/v$VERSION" -o "$CACHE/release.json"

stage=".build"
rm -rf "$stage" && mkdir -p "$stage"
cp -r package/. "$stage/"
mkdir -p "$stage/app/bin" "$stage/app/licenses"

for arch in arm64 amd64; do
  name="Cleanuparr-$VERSION-linux-$arch"
  file="$name.zip"

  if [ ! -f "$CACHE/$file" ]; then
    curl -fsSL "https://github.com/Cleanuparr/Cleanuparr/releases/download/v$VERSION/$file" -o "$CACHE/$file.part"
    mv "$CACHE/$file.part" "$CACHE/$file"
  fi
  digest="$(python -I - "$CACHE/release.json" "$file" <<'PY'
import json, sys
for a in json.load(open(sys.argv[1]))["assets"]:
    if a["name"] == sys.argv[2]:
        print(a["digest"].split(":", 1)[1])
PY
)"
  [ -n "$digest" ] || { echo "No digest for $file" >&2; exit 1; }
  echo "$digest  $CACHE/$file" | sha256sum -c --quiet -

  # The release folder becomes cleanuparr-<arch>/bin (fixperms.py makes bin/ executable).
  dir="$stage/app/cleanuparr-$arch"
  mkdir -p "$dir"
  unzip -q "$CACHE/$file" -d "$dir"
  mv "$dir/$name" "$dir/bin"

  (cd src && CGO_ENABLED=0 GOOS=linux GOARCH=$arch \
    go build -trimpath -ldflags="-s -w" -o "../$stage/app/bin/gateway-$arch" \
    github.com/ValentinDoche/gateway-fygoos/cmd/gateway)
done

# Cleanuparr is GPL-3.0; the release ships only a bundled library's MIT license.
[ -f "$CACHE/LICENSE" ] || curl -fsSL \
  "https://raw.githubusercontent.com/Cleanuparr/Cleanuparr/v$VERSION/LICENSE" -o "$CACHE/LICENSE"
cp "$CACHE/LICENSE" "$stage/app/licenses/Cleanuparr-LICENSE"
cp "$stage/app/cleanuparr-amd64/bin/LICENSE-MIT" "$stage/app/licenses/Transmission.API.RPC-LICENSE"

(cd "$stage" && "$FNPACK" build --nosign)
mv "$stage"/*.fpk dist/cleanuparr.fpk
python -I tools/fixperms.py dist/cleanuparr.fpk
rm -rf "$stage"
echo "Built dist/cleanuparr.fpk (Cleanuparr $VERSION)"
