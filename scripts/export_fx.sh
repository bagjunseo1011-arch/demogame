#!/usr/bin/env bash
# Rebuilds assets/fx from tools/pixelfx (pinned below) and fx_src. Run from the repo root.
set -euo pipefail
PIXELFX_COMMIT=a841596
ROOT="$(pwd -W)"
[ -d tools/pixelfx ] || git clone https://github.com/patch-gg/pixelfx tools/pixelfx
git -C tools/pixelfx checkout -q "$PIXELFX_COMMIT" -- src tools
cp -r fx_src/. tools/pixelfx/src/fx/
cd tools/pixelfx

# id look: writes assets/fx/hero_<look>_<name>.{png,json}
hero() {
  local id=$1 look=$2 pal=$3 name=${1#*/}
  HERO_PAL="$pal" node --import "file:///$ROOT/scripts/hero_pal.mjs" tools/act.mjs "$id" --sheet --no-target
  local base="records/act/${id/\//-}.sheet"
  cp "$base.png" "$ROOT/assets/fx/hero_${look}_$name.png"
  cp "$base.json" "$ROOT/assets/fx/hero_${look}_$name.json"
}
# id [opts-json] [out-name]: writes assets/fx/<out-name>.{png,json}
fx() {
  local id=$1 opts=${2:-} name=${3:-${1#*/}} src=${1#*/}
  node tools/render.mjs "$id" --sheet ${opts:+--opts "$opts"}
  cp "records/$id/$src.png" "$ROOT/assets/fx/$name.png"
  cp "records/$id/$src.json" "$ROOT/assets/fx/$name.json"
}

AZURE='{"A":"#7fd8e8","B":"#3fa7c9","C":"#2a7aa3","D":"#1f5580","E":"#2a6a90","F":"#1b4468","G":"#16304d","J":"#10233a","m":"#ffd25a"}'
EMBER='{"A":"#ffc09a","B":"#ec7a5a","C":"#c24a48","D":"#8a2f40","E":"#a83a44","F":"#6a2238","G":"#4a1830","J":"#311022","m":"#ffe28a"}'
VERDANT='{"A":"#c4eb8a","B":"#7fc25a","C":"#4f9445","D":"#2f6a3f","E":"#3f7f42","F":"#245236","G":"#1a3a2c","J":"#112620","m":"#ffd25a"}'

for entry in "azure:$AZURE" "ember:$EMBER" "verdant:$VERDANT"; do
  look=${entry%%:*} pal=${entry#*:}
  for id in hero/idle melee/sword-slash; do hero "$id" "$look" "$pal"; done
done
fx critters/slime
