#!/bin/bash
# Export the web build and package it for artifact hosting.
set -e
cd "$(dirname "$0")/.."
mkdir -p build/web
godot --headless --export-release "Web" build/web/index.html 2>&1 | grep -E "ERROR|error" | grep -v "savepack" || true
OUT=${1:-build/web_pkg}
[ -f "$OUT/thumb.jpg" ] && cp "$OUT/thumb.jpg" /tmp/_thumb.jpg
python3 tools/package_web.py build/web "$OUT"
[ -f /tmp/_thumb.jpg ] && cp /tmp/_thumb.jpg "$OUT/thumb.jpg"
rm -f "$OUT"/*.import
