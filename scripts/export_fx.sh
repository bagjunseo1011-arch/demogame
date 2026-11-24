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

# id name [opts-json] [fps] [shift] [hit]: a skill effect without a body, as assets/fx/fx_<name>.
# shift moves it that many px right (onto the monster, 62 px off); hit sets when it lands, for effects
# without their own timing or whose first hit is not the one that reaches the monster.
skill() {
  local id=$1 name=$2 opts=${3:-} fps=${4:-30} shift=${5:-0} hit=${6:-} src=${1#*/}
  node tools/render.mjs "$id" --sheet --no-actor --fps "$fps" ${opts:+--opts "$opts"}
  cp "records/$id/$src.png" "$ROOT/assets/fx/fx_$name.png"
  node -e '
    const fs = require("fs"), [from, to, shift, hit] = process.argv.slice(1), j = JSON.parse(fs.readFileSync(from, "utf8")), p = j.meta.pixelfx;
    p.pivot[0] -= +shift;
    if (hit) p.act = { ...p.act, hits: [{ t: +hit, freeze: 0.12, shake: 0.22, amp: 2, push: 2.4 }] };
    fs.writeFileSync(to, JSON.stringify(j, null, 1));
  ' "records/$id/$src.json" "$ROOT/assets/fx/fx_$name.json" "$shift" "$hit"
}
skill melee/spin-slash spin-slash '' 20
skill melee/sword-slash blood-slash '{"palette":["#14040a","#3a0a14","#6a101c","#a01824","#d42a30","#ff5a50","#ff9a8a"]}'
skill hero/quake-short quake '' 12 31 0.45
skill melee/thrust thrust
skill hero/fire-blast fire-blast '' 20
skill impacts/shield-block mana-shield '{"palette":["#140a26","#2b1252","#481c88","#6b2cc0","#9a48ec","#c684ff","#ecc8ff","#ffffff"]}' 20
skill hero/fire-ring-short fire-ring '' 12 0 0.6
skill hero/smite-short smite '' 12 62 0.7
skill hero/meteor-short meteor '' 12 62 0.8
skill hero/aimed-shot aimed-shot '' 20
skill impacts/heavy-landing heavy-landing '' 20
skill hero/poison-arrow poison-arrow
skill hero/arrow-volley arrow-volley
skill hero/wind-arrow wind-arrow '' 20
