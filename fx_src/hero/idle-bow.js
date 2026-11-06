// Stands ready with a bow, breathing. The first pose matches hero/bow-shot.
import { READY } from "../../core/index.js";
import { BOW_REST } from "./_gear.js";

export const meta = {
  name: "Archer idle",
  desc: "The archer stands with a bow held low, chest rising and falling.",
  tags: ["hero", "idle", "archer", "loop"],
  size: [64, 80],
  origin: [20, 68],
  duration: 1.5,
  loop: true,
  fps: 12,
  bg: "ground",
  actor: 2,
  options: { seed: 1 },
};

const REST = { ...READY, ...BOW_REST, x: -6 };
const IN = { ...REST, crouch: 4, fy: -19, by: -16, sa: -0.36 };
export const act = {
  target: false,
  poses: [[0, REST], [0.75, IN], [1.5, REST]],
};

export function draw(p, t) {
  p.glow(-6, -14, 22, 0x7fc25a, 0.05 + 0.015 * Math.sin((t / meta.duration) * Math.PI * 2));
}
