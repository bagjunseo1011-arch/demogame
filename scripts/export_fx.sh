#!/usr/bin/env bash
# Rebuilds assets/fx from tools/pixelfx (pinned below) and fx_src. Run from the repo root.
set -euo pipefail
PIXELFX_COMMIT=a841596
ROOT="$(pwd -W)"
[ -d tools/pixelfx ] || git clone https://github.com/patch-gg/pixelfx tools/pixelfx
git -C tools/pixelfx checkout -q "$PIXELFX_COMMIT" -- src tools
cp -r fx_src/. tools/pixelfx/src/fx/
cd tools/pixelfx

# id look [out-name]: writes assets/fx/hero_<look>_<name>.{png,json}
hero() {
  local id=$1 look=$2 pal=$3 name=${4:-${1#*/}}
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
MAGE='{"A":"#d8b8ff","B":"#a87ae8","C":"#7a4fc4","D":"#553091","E":"#6a3fa8","F":"#432478","G":"#301a58","J":"#1f103c","m":"#ffd25a"}'
ARCHER='{"A":"#c4eb8a","B":"#7fc25a","C":"#4f9445","D":"#2f6a3f","E":"#3f7f42","F":"#245236","G":"#1a3a2c","J":"#112620","m":"#ffd25a"}'

for id in hero/idle melee/sword-slash melee/heavy-cleave; do hero "$id" azure "$AZURE"; done
hero hero/idle-staff mage "$MAGE" idle
hero hero/fire-bolt mage "$MAGE"
hero hero/thunder-bolt mage "$MAGE"
hero hero/idle-bow archer "$ARCHER" idle
hero hero/bow-shot archer "$ARCHER"
hero hero/bow-power archer "$ARCHER"
for entry in "azure:$AZURE" "mage:$MAGE" "archer:$ARCHER"; do
  look=${entry%%:*} pal=${entry#*:}
  for id in ui/level-up impacts/shield-block holy/heal spawn/shatter-death; do hero "$id" "$look" "$pal"; done
done
fx critters/slime
fx ui/quest-complete
fx ui/quest-complete '{"text":"VICTORY!"}' victory
fx ui/quest-complete '{"text":"DEFEAT","ribbon":["#16121e","#2a2436","#46405a","#6a6282","#8a8298","#a8a0bc","#c8c2d6"],"palette":["#1a1622","#3a3448","#5a5470","#7a7490","#9a94ac","#c0bad0","#e0dcec","#ffffff"]}' defeat
for id in frog snake bat eyeball wisp ghost flying-skull jellyfish boss-slime boss-golem boss-wraith boss-dday; do fx critters/$id; done
for id in meadow cave ruins; do fx scenes/$id; done
fx impacts/hit-spark
fx impacts/crit-hit
fx spawn/poof
