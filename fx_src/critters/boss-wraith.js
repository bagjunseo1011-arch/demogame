import { fit, clamp, cycle, hex, TAU } from "../../core/index.js";
import { Grid, shift, shadow, lnoise } from "./_lib.js";

export const meta = {
  name: "Ruin wraith",
  desc: "A tall hooded wraith in tattered robes hovers over the floor, a pale skull in its hood, one bony hand on a staff topped with a burning green orb; the hem streams and rags flutter.",
  tags: ["critter", "boss", "wraith", "undead", "lich", "float", "monster", "loop"],
  size: [124, 142],
  origin: [62, 126],
  duration: 3,
  loop: true,
  fps: 30,
  bg: "ground",
  options: { palette: ["#0c0a18", "#1c1630", "#33264f", "#523b78", "#7a5aa6", "#a98ad0", "#e0d0f4"], flame: ["#0d3a2a", "#1f8a5a", "#4fe08a", "#b8ffcc", "#ffffff"], seed: 1 },
};

const D = meta.duration, GRID = new Grid(-48, -112, 96, 128);
const BONE = ["#4a4238", "#8a7f6c", "#c8bda6", "#f2ead8"].map(hex);

export function draw(p, time, o) {
  const t = shift(time, D, o.seed), C = fit(o.palette, 7), F = fit(o.flame, 5).map((c) => (typeof c === "number" ? c : hex(c))), g = GRID, a = (t / D) * TAU;
  const y0 = -6 - 3 * Math.sin(a) - 3, sway = 2 * Math.sin(a + 0.6);
  const top = -96;
  // half-width of the robe at height h above the hem, with a hood on narrow shoulders
  const robe = (h) => {
    if (h > 88) return -1;
    if (h > 74) return 10 * Math.sqrt(Math.max(0, 1 - ((h - 74) / 14) ** 2)) + 2;
    if (h > 62) return 12 + (74 - h) * 0.7;
    return 20 + (62 - h) * 0.22;
  };
  const inside = (x, y) => {
    const h = y0 - y, X = x - sway * clamp(1 - h / 70);
    if (h < -14) return false;
    const hw = robe(Math.max(0, h));
    if (hw < 0 || Math.abs(X) > hw) return false;
    if (h < 0) {
      // the hem: long torn tatters that stream and lift in turn
      const j = Math.floor((X + 40) / 7), len = 14 * (0.45 + 0.55 * Math.abs(Math.sin(j * 1.9))) * (0.75 + 0.25 * Math.sin(a * 2 - j));
      if (-h > len - 3 * (Math.abs(((X + 40) % 7) - 3.5) / 3.5) ** 2 * 3) return false;
    }
    return true;
  };
  g.clear();
  g.shade(-44, -104, 44, 4, (x, y) => {
    if (!inside(x, y)) return 0;
    const h = y0 - y, X = (x - sway) * (1 + clamp((h - 20) / 60) * 0.7), fold = Math.sin(X * 0.21 + 1.1) + 0.7 * Math.sin(X * 0.47 + h * 0.03 + lnoise(t, D, 2, h * 0.05) * 1.1);
    let i = fold > 0.7 ? 4 : fold > -0.5 ? 3 : 2;
    if (x > 8) i = Math.max(1, i - 1);
    if (!inside(x - 3, y - 2)) i = Math.min(6, i + 1);
    if (!inside(x + 3, y + 2)) i = 1;
    return C[i];
  });
  // the hood's dark mouth and the skull inside it
  const hy = y0 - 78, hx = sway * 0.2;
  for (let y = -11; y <= 9; y++)
    for (let x = -9; x <= 9; x++)
      if ((x / 8.8) ** 2 + (y / 10.5) ** 2 <= 1) g.set(hx + x, hy + y, C[0]);
  for (let y = -8; y <= 7; y++)
    for (let x = -6; x <= 6; x++) {
      const cranium = (x / 6.2) ** 2 + ((y + 2) / 6) ** 2 <= 1, jaw = y >= 2 && y <= 7 && Math.abs(x) <= 4;
      if (cranium || jaw) g.set(hx + x, hy + y, BONE[x + y < -6 ? 3 : x + y > 6 ? 1 : 2]);
    }
  for (const s of [-1, 1]) {
    for (let y = -3; y <= 0; y++) for (let x = 1; x <= 3; x++) if (x !== 3 || y === -2 || y === -1) g.set(hx + s * x - (s < 0 ? 1 : 0), hy + y, BONE[0]);
    g.set(hx + s * 2 - (s < 0 ? 1 : 0), hy - 1, F[3]);
  }
  g.set(hx, hy + 2, BONE[0]); g.set(hx - 1, hy + 2, BONE[0]);
  for (let x = -3; x <= 3; x += 2) { g.set(hx + x, hy + 5, BONE[0]); g.set(hx + x, hy + 6, BONE[0]); }
  // the staff held out to the left, towards the hero, with a bony hand
  const sx = -30, sy = y0 - 4;
  for (let y = sy; y > y0 - 84; y--) { g.set(sx, y, BONE[1]); g.set(sx + 1, y, BONE[0]); }
  for (let k = 0; k < 18; k++) { g.set(-14 - k, y0 - 44 + k * 0.1, C[k < 12 ? 3 : 2]); g.set(-14 - k, y0 - 43 + k * 0.1, C[2]); g.set(-14 - k, y0 - 42 + k * 0.1, C[1]); }
  for (let y = -3; y <= 2; y++) for (let x = -4; x <= 3; x++) if (Math.abs(x) + Math.abs(y) < 6) g.set(sx + x, y0 - 43 + y, BONE[x + y < 0 ? 3 : 2]);
  g.outline((x, y, nx, ny) => (ny > 0 ? C[0] : C[1]), 1);
  g.draw(p, 1);
  // the orb: a hot core in a flickering flame
  const ox = sx + 0.5, oy = y0 - 90, fl = 0.5 + 0.5 * Math.sin(a * 5);
  for (let y = -12; y <= 8; y++)
    for (let x = -9; x <= 9; x++) {
      const v = (y + 12) / 20, w = (0.25 + 0.75 * Math.sin(v * Math.PI * 0.72)) * (6.5 + 1.2 * lnoise(t, D, 4, y * 0.2));
      const wob = 1.4 * lnoise(t, D, 3, y * 0.14 + 3);
      if (Math.abs(x - wob * (1 - v)) > w) continue;
      const d = Math.abs(x - wob * (1 - v)) / w + (1 - v) * 0.5;
      p.dot(ox + x, oy + y, F[d < 0.4 ? 4 : d < 0.7 ? 3 : d < 1 ? 2 : 1]);
    }
  p.glow(ox, oy + 2, 26 + 6 * fl, F[2], 0.5);
  cycle(t, D, 14, 3, (r) => r.range(0.5, 1), (age, L, r) => {
    const k = age / L, x = ox + r.range(-5, 5) + 3 * Math.sin(age * 6 + r.range(0, 6)), y = oy - 8 - 34 * age;
    p.dot(x, y, k < 0.5 ? F[3] : F[2], (1 - k) * 1);
  });
  // cold rags of mist shed from the hem
  cycle(t, D, 16, 11, (r) => r.range(1.2, 2), (age, L, r) => {
    const k = age / L, x = r.range(-26, 26) + 5 * Math.sin(age * 2 + r.range(0, 6)), y = y0 + 6 + 9 * age;
    p.dot(x, y, C[k < 0.5 ? 5 : 4], Math.min(1, k * 6) * (1 - k));
  });
  p.glow(hx, hy, 12, F[2], 0.2);
}

export function drawBack(p, time, o) {
  const C = fit(o.palette, 7), F = fit(o.flame, 5);
  shadow(p, 0, 1, 34, 3.5, C[0], 0.6);
  p.glow(0, -1, 40, F[1], 0.14);
}
