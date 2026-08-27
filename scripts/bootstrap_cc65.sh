#!/usr/bin/env sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
DEST="$ROOT/.tools/cc65"
REVISION="e11fb5c39371046ebe25485f984f644c5a0d65d3"

if [ -x "$DEST/bin/ca65" ] && [ -x "$DEST/bin/ld65" ]; then
    exit 0
fi

mkdir -p "$ROOT/.tools"
rm -rf "$DEST"
echo "Cloning cc65 at $REVISION..."
git clone --quiet https://github.com/cc65/cc65.git "$DEST"
git -C "$DEST" checkout --quiet "$REVISION"
echo "Building ca65 and ld65..."
make -C "$DEST" -j2 ca65 ld65
