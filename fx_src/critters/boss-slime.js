import { fit, clamp, lerp, cycle, hex, TAU } from "../../core/index.js";
import { Grid, shift, shadow, lnoise } from "./_lib.js";

export const meta = {
  name: "Crowned slime",
  desc: "A huge glossy slime wearing a small gold crown: it breathes in a slow heave, its surface ripples, bubbles climb through its body, it blinks and glowers.",
  tags: ["critter", "boss", "slime", "monster", "loop"],
  size: [116, 112],
  origin: [58, 100],
  duration: 2.4,
  loop: true,
  fps: 30,
  bg: "ground",
  options: { palette: ["#061412", "#0b2f2b", "#12594a", "#1f8f4f", "#47c752", "#a6f06a", "#f0ffd2"], seed: 1 },
};

const D = meta.duration, GRID = new Grid(-44, -84, 88, 88);
const GOLD = ["#5a3210", "#a8641a", "#e8a82e", "#ffd25a", "#fff3b0"].map(hex), GEM = hex("#ec3d5a"), GEM2 = hex("#ffb4c0");

// half-width h px above the floor: a heavy dome that sags into a wide foot
function halfW(h, W, H) {
  if (h < 0 || h > H) return -1;
  const v = h / H;
  const dome = Math.sqrt(Math.max(0, 1 - v ** 2.3));
  return W * dome * (1 + 0.1 * clamp(1 - v * 4));
}

export function draw(p, time, o) {
  const t = shift(time, D, o.seed), C = fit(o.palette, 7), g = GRID, a = (t / D) * TAU;
  const heave = Math.sin(a), W = 34 * (1 - 0.05 * heave), H = 52 * (1 + 0.06 * heave);
  const inside = (x, y) => {
    const h = -y, hw = halfW(h, W, H) + 1.1 * lnoise(t, D, 2, h * 0.09);
    return hw >= 0 && Math.abs(x) <= hw;
  };
  const lx = -14, ly = -H - 2;
  const lit = (x, y, k) => inside(lx + (x - lx) / k, ly + (y - ly) / k);
  g.clear();
  g.shade(-42, -H - 3, 42, 2, (x, y, s) => {
    if (!inside(x, y)) return 0;
    let i = lit(x, y, 0.55) ? 5 : lit(x, y, 0.78) ? 4 : 3;
    if (!inside(x + 5, y + 4)) i = 2;
    if (!inside(x + 2.5, y + 2)) i = Math.min(i, 2);
    // the wet floor line, and a gloss arc up the left shoulder
    if (y > -3) i = Math.min(i, 2);
    if (!inside(x - 3.5, y - 3.5) && inside(x - 1.6, y - 1.6) && x < 2) i = 6;
    s.a = 0.96;
    return C[i];
  });
  // bubbles rising through it
  cycle(t, D, 9, 5, (r) => r.range(1.2, 2.2), (age, L, r) => {
    const k = age / L, x = r.range(-20, 20) + 1.5 * Math.sin(age * 3 + r.range(0, 6)), y = -4 - k * (H * 0.7), R2 = r.range(1, 2.2);
    if (!inside(x, y)) return;
    for (let yy = -2; yy <= 2; yy++)
      for (let xx = -2; xx <= 2; xx++)
        if (xx * xx + yy * yy <= R2 * R2) g.set(x + xx, y + yy, xx + yy < 0 ? C[5] : C[4], 0.9);
    g.set(x - 1, y - 1, C[6]);
  });
  // two slanted, glaring eyes and a wide flat mouth
  const ey = -H * 0.56, blink = t > 1.86 && t < 1.98, look = Math.round(1.4 * Math.sin(a * 2 + 0.6));
  for (const s of [-1, 1]) {
    const ex = s * 11;
    for (let yy = 0; yy < 9; yy++)
      for (let xx = 0; xx < 7; xx++) {
        const cx = ex + xx - 3, slant = -s * (cx - ex) * 0.5;
        if (((xx - 3) / 3.4) ** 2 + ((yy - 4) / 4.6) ** 2 > 1 || yy < 1.5 + slant) continue;
        if (blink) { if (yy === 5) g.set(cx, ey + yy, C[0]); continue; }
        g.set(cx, ey + yy, C[0]);
      }
    if (!blink) {
      g.set(ex + look - 1, ey + 3, C[6]); g.set(ex + look, ey + 3, C[6]); g.set(ex + look - 1, ey + 4, C[6]);
      for (let k = -5; k <= 5; k++) { const by = ey + 1 - Math.round(s * k * 0.55); g.set(ex + k, by, C[0]); g.set(ex + k, by - 1, C[0]); }
    }
  }
  // a wide scowl with square teeth
  const my = ey + 15, gape = 4 + Math.round(heave);
  for (let x = -12; x <= 12; x++) {
    const curve = Math.round((Math.abs(x) / 12) ** 2 * -3);
    for (let k = 0; k <= gape; k++) {
      const edge = k === 0 || k === gape;
      g.set(x, my + curve + k + 3, edge ? C[0] : C[1]);
    }
    if (Math.abs(x) % 5 < 3 && Math.abs(x) < 11) { g.set(x, my + curve + 4, C[6]); g.set(x, my + curve + 5, C[5]); }
  }
  g.outline((x, y, nx, ny) => (ny > 0 ? C[1] : C[2]), 1);
  // the crown perched on top, riding the heave
  const top = -H - 1, cw = 11;
  for (let x = -cw; x <= cw; x++) {
    const u = Math.abs(x) / cw, peak = Math.abs(Math.sin(((x + cw) / (2 * cw)) * Math.PI * 3)) * 7;
    for (let yy = 0; yy < 5 + peak; yy++) {
      const shade = yy < 2 ? 1 : x + yy < 0 ? 3 : 2, tip = yy > 3 + peak ? 4 : shade;
      g.set(x, top - yy + Math.round(u * 1.5), GOLD[tip]);
    }
    g.set(x, top + 1 + Math.round(u * 1.5), GOLD[0]);
  }
  for (const x of [-6, 0, 6]) { g.set(x, top - 2, GEM); g.set(x + 1, top - 2, GEM); g.set(x, top - 3, GEM2); g.set(x + 1, top - 3, GEM); }
  g.draw(p, 1);
  // a glint that runs round the crown
  const gx = lerp(-cw, cw, (t / D) % 1), gh = Math.abs(Math.sin(((gx + cw) / (2 * cw)) * Math.PI * 3)) * 7;
  p.dot(gx, top - 4 - gh * 0.6, GOLD[4]);
  p.glow(gx, top - 4, 10, GOLD[3], 0.35);
  p.glow(0, -H * 0.5, 62, C[4], 0.2);
}

export function drawBack(p, time, o) {
  const C = fit(o.palette, 7);
  shadow(p, 0, 1, 42, 4, C[0], 0.7);
}
