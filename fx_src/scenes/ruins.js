import { fit, fract, TAU } from "../../core/index.js";

export const meta = {
  name: "Moonlit ruins",
  desc: "A dark battle backdrop: broken colonnades against a violet night under a low moon, cracked flagstones, pale embers drifting up.",
  tags: ["scene", "background", "ruins", "moon", "night", "loop"],
  size: [180, 150],
  origin: [0, 0],
  duration: 4,
  loop: true,
  fps: 12,
  bg: "ground",
  options: { palette: ["#0d0b1c", "#161230", "#211a42", "#2e2552", "#40365f", "#5a4f78", "#8a7fa0"], moon: ["#8a86b0", "#c8c4e0", "#f4f0ff"], seed: 1 },
};

const FLOOR = 124, D = meta.duration;
const hash = (x, y) => fract(Math.sin(x * 127.1 + y * 311.7) * 43758.5453);

export function draw(p, t, o) {
  const C = fit(o.palette, 7), M = fit(o.moon, 3), ph = (t / D) * TAU;
  const mx = 128, my = 34, mr = 15;
  // [x, width, height]: the near colonnade, some of them snapped off
  const near = [[14, 11, 96], [50, 11, 60], [152, 12, 104], [176, 10, 44]];
  const far = [[30, 7, 62], [72, 7, 74], [96, 7, 40], [122, 7, 70], [140, 7, 46]];
  const inPillar = (list, x, y) => {
    for (const [cx, w, h] of list) {
      const hw = w / 2, broke = FLOOR - h + 4 * Math.sin(x * 0.9 + cx);
      if (Math.abs(x - cx) <= hw && y >= broke) return [cx, hw];
    }
    return null;
  };
  p.shade(0, 0, 180, 150, (x, y) => {
    if (y >= FLOOR) {
      const row = y - FLOOR, flagW = row < 6 ? 16 : row < 14 ? 22 : 30, off = row < 6 ? 0 : row < 14 ? 7 : 3;
      const seam = Math.floor(x + off) % flagW === 0 || row === 6 || row === 14, band = row < 2 ? 5 : row < 6 ? 4 : row < 14 ? 3 : 2;
      const n = hash(Math.floor((x + off) / flagW), row < 6 ? 1 : row < 14 ? 2 : 3);
      return C[seam ? 1 : n > 0.7 ? Math.min(band + 1, 5) : band];
    }
    const d = Math.hypot(x - mx, y - my);
    if (d < mr) {
      const crater = Math.hypot(x - mx + 5, y - my + 3) < 3.2 || Math.hypot(x - mx - 4, y - my - 5) < 2.4 || Math.hypot(x - mx - 6, y - my + 6) < 1.6;
      return M[crater || d > mr - 1.2 ? 1 : 2];
    }
    const n = inPillar(near, x, y);
    if (n) {
      const u = (x - n[0]) / n[1], drum = Math.floor(y) % 14 === 0;
      if (drum) return C[1];
      // fluted, lit from the moon on the right
      return C[u > 0.55 ? 5 : u > 0 ? 4 : u > -0.5 ? 3 : 2];
    }
    if (inPillar(far, x, y)) return C[2];
    if (y > FLOOR - 12 + 5 * Math.sin(x * 0.06) + 2 * Math.sin(x * 0.31)) return C[2];
    return C[y > 88 ? 1 : 0];
  });
  p.glow(mx, my, 44, M[1], 0.18);
  // a lintel still spanning two far columns
  p.rect(66, FLOOR - 76, 62, 4, C[3]);
  p.rect(66, FLOOR - 72, 62, 1, C[1]);
  // stars
  for (let i = 0; i < 18; i++) {
    const x = hash(i, 1) * 180, y = hash(i, 2) * 60, tw = 0.5 + 0.5 * Math.sin(ph * (1 + (i % 2)) + i);
    if (Math.hypot(x - mx, y - my) > mr + 2) p.dot(x, y, tw > 0.55 ? M[1] : C[4]);
  }
  // rubble
  for (let i = 0; i < 9; i++) {
    const x = hash(i, 5) * 180, w = 2 + hash(i, 6) * 5, y = FLOOR - 1 + hash(i, 7) * 3;
    p.rect(x, y, w, 2, C[4]);
    p.rect(x, y, w, 1, C[5]);
  }
  // pale embers drifting up, looping
  for (let i = 0; i < 10; i++) {
    const u = (t / D + hash(i, 8)) % 1, x = hash(i, 9) * 180 + 6 * Math.sin(u * TAU + i), y = FLOOR - u * 90;
    const a = Math.min(1, u * 5) * Math.min(1, (1 - u) * 3);
    p.dot(x, y, M[1], a);
    p.glow(x, y, 4, M[0], 0.2 * a);
  }
}
