import { fit, clamp, cycle, hex, TAU } from "../../core/index.js";
import { Grid, shift, shadow } from "./_lib.js";

export const meta = {
  name: "Crystal golem",
  desc: "A hulking stone golem with violet crystals growing from its shoulders: it stands braced with heavy fists, chest core pulsing, eyes burning, grit trickling from its joints.",
  tags: ["critter", "boss", "golem", "stone", "crystal", "monster", "loop"],
  size: [120, 130],
  origin: [60, 118],
  duration: 2.8,
  loop: true,
  fps: 30,
  bg: "ground",
  options: { palette: ["#14121c", "#2a2733", "#46424f", "#6a6470", "#938b90", "#c2b8b0", "#efe6d8"], crystal: ["#2a1250", "#5a2aa8", "#9a5cf0", "#d0a4ff", "#ffffff"], seed: 1 },
};

const D = meta.duration, GRID = new Grid(-46, -106, 92, 110);

// a rounded box test: does (x, y) fall in the block centred at (cx, cy) with half sizes (hw, hh)?
const block = (x, y, cx, cy, hw, hh, r = 3) => {
  const dx = Math.max(Math.abs(x - cx) - (hw - r), 0), dy = Math.max(Math.abs(y - cy) - (hh - r), 0);
  return dx * dx + dy * dy <= r * r;
};

export function draw(p, time, o) {
  const t = shift(time, D, o.seed), C = fit(o.palette, 7), K = fit(o.crystal, 5).map((c) => (typeof c === "number" ? c : hex(c))), g = GRID, a = (t / D) * TAU;
  const bob = Math.round(1.6 * (1 - Math.cos(a))), sway = Math.sin(a);
  // back to front, each shaded on its own so the blocks stay separate
  const parts = [
    { cx: -13, cy: -11, hw: 9, hh: 12 }, // legs
    { cx: 13, cy: -11, hw: 9, hh: 12 },
    { cx: 0, cy: -24 - bob * 0.3, hw: 15, hh: 6 }, // hips
    { cx: 0, cy: -47 - bob, hw: 21, hh: 18, r: 6 }, // chest
    { cx: 0, cy: -71 - bob, hw: 11, hh: 9, r: 4 }, // head
    { cx: -29, cy: -48 - bob, hw: 8, hh: 13, r: 4 }, // arms
    { cx: 29, cy: -48 - bob, hw: 8, hh: 13, r: 4 },
    { cx: -31 - sway, cy: -24 - bob * 0.5, hw: 10, hh: 11, r: 4 }, // fists
    { cx: 31 + sway, cy: -24 - bob * 0.5, hw: 10, hh: 11, r: 4 },
  ];
  g.clear();
  for (const q of parts) {
    const inside = (x, y) => block(x, y, q.cx, q.cy, q.hw, q.hh, q.r ?? 3);
    g.shade(q.cx - q.hw, q.cy - q.hh, q.cx + q.hw, q.cy + q.hh, (x, y) => {
      if (!inside(x, y)) return 0;
      let i = 3;
      if (!inside(x - 1.5, y - 1.5)) i = 5;
      else if (!inside(x - 3.5, y - 3.5)) i = 4;
      if (!inside(x + 1.5, y + 1.5)) i = 0;
      else if (!inside(x + 3.5, y + 2.5)) i = 2;
      const nx = Math.floor((x + 90) / 9), ny = Math.floor((y + 120) / 7), odd = (nx * 7 + ny * 13) % 5;
      if (i === 3 && odd === 1) i = 2;
      if (i === 3 && odd === 3 && Math.floor(x + y) % 6 === 0) i = 1;
      return C[i];
    });
  }
  // shoulder crystals: tall facets, the left face lit
  const shard = (bx, by, w, h, lean) => {
    for (let k = 0; k < h; k++) {
      const hw = w * (1 - k / h) ** 0.8, cx = bx + lean * k;
      for (let x = -hw; x <= hw; x++) {
        const i = x < -hw * 0.35 ? 3 : x < hw * 0.3 ? 2 : 1;
        g.set(cx + x, by - k, K[i]);
      }
      if (k % 3 === 0) g.set(cx - hw * 0.6, by - k, K[4]);
    }
  };
  for (const s of [-1, 1]) {
    shard(s * 30, -60 - bob, 6, 28, s * 0.22);
    shard(s * 22, -64 - bob, 4, 18, s * 0.08);
    shard(s * 36, -59 - bob, 3.5, 14, s * 0.5);
  }
  // the chest core, pulsing
  const pulse = 0.5 + 0.5 * Math.sin(a * 2), cy = -48 - bob;
  for (let y = -7; y <= 7; y++)
    for (let x = -7; x <= 7; x++) {
      const d = Math.abs(x) + Math.abs(y);
      if (d <= 7) g.set(x, cy + y, d <= 2 ? K[4] : d <= 4 ? K[3] : d <= 6 ? K[2] : K[1]);
      else if (d <= 9) g.set(x, cy + y, C[1]);
    }
  // burning eyes in a dark brow slit
  const ey = -73 - bob;
  for (let x = -8; x <= 8; x++) { g.set(x, ey - 1, C[0]); g.set(x, ey, C[0]); g.set(x, ey + 1, C[0]); }
  for (const s of [-1, 1]) for (let k = 2; k <= 6; k++) g.set(s * k, ey, K[k < 4 ? 4 : 3]);
  g.outline((x, y, nx, ny) => (ny > 0 ? C[0] : C[1]), 1);
  g.draw(p, 1);
  // grit trickling from the joints
  cycle(t, D, 12, 7, (r) => r.range(0.5, 0.9), (age, L, r) => {
    const x = r.pick ? r.pick([-27, 27, -12, 12]) + r.range(-3, 3) : r.range(-27, 27), y = -32 - bob + 120 * age * age;
    if (y < 0) p.dot(x, y, age / L < 0.5 ? C[3] : C[2]);
  });
  // motes off the crystals
  cycle(t, D, 10, 9, (r) => r.range(1, 1.8), (age, L, r) => {
    const k = age / L, s = r.chance(0.5) ? -1 : 1, x = s * r.range(22, 40), y = -72 - bob - r.range(0, 12) - 16 * k;
    p.dot(x, y, k < 0.5 ? K[3] : K[2], Math.min(1, (1 - k) * 2));
    p.glow(x, y, 5, K[2], 0.3 * (1 - k));
  });
  p.glow(0, cy, 22 + 8 * pulse, K[2], 0.32 + 0.22 * pulse);
  for (const s of [-1, 1]) p.glow(s * 31, -74 - bob, 18, K[2], 0.26);
  p.glow(0, ey, 11, K[3], 0.4);
}

export function drawBack(p, time, o) {
  const C = fit(o.palette, 7);
  shadow(p, 0, 1, 44, 4, C[0], 0.75);
}
