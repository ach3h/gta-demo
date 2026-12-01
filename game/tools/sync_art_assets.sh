#!/usr/bin/env bash
# Copy the art team's deliverables (/workspace/gta-demo/assets, source of truth) into the
# Godot project as res://assets/... (the paths used by assets/manifest.json, v1.1.0+).
# Re-run whenever GTA-美术 regenerates assets. Missing files simply fall back to procedural slices.
#   tools/sync_art_assets.sh [src_assets_dir]
# Synced: vehicles buildings props characters portraits tiles tilesets ui vfx fx palettes + manifest.json
# (previews/, scripts/, docs/ and fonts/ stay in the art repo: they are not runtime assets).
set -eu
SRC="${1:-$(cd "$(dirname "$0")/../.." && pwd)/assets}"
DST="$(cd "$(dirname "$0")/.." && pwd)/assets"
mkdir -p "$DST"
for d in vehicles buildings props characters portraits tiles tilesets ui vfx fx palettes; do
  if [ -d "$SRC/$d" ]; then
    mkdir -p "$DST/$d"
    # one level of sub folders too (e.g. ui/touch/btn_*.png, manifest v1.2.0)
    (cd "$SRC/$d" && find . -maxdepth 2 -type f \( -name '*.png' -o -name '*.json' -o -name '*.hex' -o -name '*.md' \) -print) | while IFS= read -r f; do
      mkdir -p "$DST/$d/$(dirname "$f")"
      cp -u "$SRC/$d/$f" "$DST/$d/$f"
    done
  fi
done
[ -f "$SRC/manifest.json" ] && cp -u "$SRC/manifest.json" "$DST/manifest.json"
echo "synced art: $SRC -> $DST (manifest $(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['version'])" "$DST/manifest.json" 2>/dev/null || echo '?'))"
find "$DST" -type f -name '*.png' | sed "s|$DST/|  res://assets/|" | sort
