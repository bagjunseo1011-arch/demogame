#!/usr/bin/env bash
# Rebuilds assets/fx from tools/pixelfx (pinned below) and fx_src. Run from the repo root.
set -euo pipefail
PIXELFX_COMMIT=a841596
ROOT="$(pwd -W)"
[ -d tools/pixelfx ] || git clone https://github.com/patch-gg/pixelfx tools/pixelfx
git -C tools/pixelfx checkout -q "$PIXELFX_COMMIT" -- src tools
cp -r fx_src/. tools/pixelfx/src/fx/
cd tools/pixelfx

# id [opts-json] [out-name]: writes assets/fx/<out-name>.{png,json}
fx() {
  local id=$1 opts=${2:-} name=${3:-${1#*/}} src=${1#*/}
  node tools/render.mjs "$id" --sheet ${opts:+--opts "$opts"}
  cp "records/$id/$src.png" "$ROOT/assets/fx/$name.png"
  cp "records/$id/$src.json" "$ROOT/assets/fx/$name.json"
}


# The attack and support effects, without a body: the heroes are sprites in assets/heroes.
for id in melee/sword-slash melee/heavy-cleave hero/fire-bolt hero/thunder-bolt hero/bow-shot hero/bow-power \
  impacts/shield-block holy/heal ui/level-up; do
  name=${id#*/}
  node tools/render.mjs "$id" --sheet --no-actor
  cp "records/$id/$name.png" "$ROOT/assets/fx/fx_$name.png"
  cp "records/$id/$name.json" "$ROOT/assets/fx/fx_$name.json"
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
