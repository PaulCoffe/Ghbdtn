#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${1:-v0.1.0-beta.1}"
DMG_NAME="Ghbdtn-${VERSION}-arm64.dmg"
STAGE_DIR="/tmp/ghbdtn_dmg_stage"

./scripts/build_app.sh

rm -rf "$STAGE_DIR" "$ROOT_DIR/$DMG_NAME"
mkdir -p "$STAGE_DIR"
cp -R "$ROOT_DIR/Ghbdtn.app" "$STAGE_DIR/Ghbdtn.app"
ln -s /Applications "$STAGE_DIR/Applications"

hdiutil create -volname "Ghbdtn" \
  -srcfolder "$STAGE_DIR" \
  -ov -format UDZO \
  "$ROOT_DIR/$DMG_NAME"

rm -rf "$STAGE_DIR"
echo "Created installer: $ROOT_DIR/$DMG_NAME"
ls -lh "$ROOT_DIR/$DMG_NAME"
