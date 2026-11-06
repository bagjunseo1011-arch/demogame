// Stands guard, breathing. The first pose matches melee/sword-slash so idle and attack join without a jump.
export const meta = {
  name: "Hero idle",
  desc: "The hero holds guard with a sword, chest rising and falling, the blade swaying a little.",
  tags: ["hero", "idle", "loop"],
  size: [64, 80],
  origin: [20, 68],
  duration: 1.5,
  loop: true,
  fps: 12,
  bg: "ground",
  actor: 2,
  options: { seed: 1 },
};

const GUARD = { crouch: 3, fx: 12, fy: -21, bx: 9, by: -21, ffx: 7, fbx: -7, weapon: "sword", sa: -0.85, x: -8 };
const IN = { ...GUARD, crouch: 4, fy: -20, by: -20, sa: -0.8 };
export const act = {
  target: false,
  poses: [[0, GUARD], [0.75, IN], [1.5, GUARD]],
};

// A faint pool of light so the hero sits on the dark stage.
export function draw(p, t) {
  p.glow(-6, -14, 22, 0x8fb8d8, 0.05 + 0.015 * Math.sin((t / meta.duration) * Math.PI * 2));
}
