#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DERIVED="$ROOT/.build/DerivedData"
DIST="$ROOT/dist"
VERSION="0.1.0"

xcodegen generate
xcodebuild -project GitNest.xcodeproj -scheme GitNest -configuration Release \
  -destination 'platform=macOS' -derivedDataPath "$DERIVED" build

APP="$DERIVED/Build/Products/Release/GitNest.app"
if [ ! -d "$APP" ]; then
  echo "Release app not found at $APP" >&2
  exit 1
fi

mkdir -p "$DIST"
ZIP="$DIST/GitNest-${VERSION}.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
(
  cd "$DIST"
  shasum -a 256 "GitNest-${VERSION}.zip" | tee "GitNest-${VERSION}.zip.sha256"
)
echo "Wrote $ZIP"
