// The archer's poison arrow: a quick low shot, green fletching and a sickly green trail.
import { chain, READY } from "../../core/index.js";
import * as arrow from "../projectiles/arrow.js";
import { BOW_REST } from "./_gear.js";

const LOOSE = 0.36, FLY = 0.1, HIT = LOOSE + FLY, TX = 60, START = 26, SPEED = (TX - START) / FLY;

export const meta = {
  name: "Poison arrow",
  desc: "A quick, low draw and a shot on a sickly green trail: green fletching and a head that drips venom.",
  tags: ["hero", "archer", "bow", "arrow", "poison", "one-shot"],
  size: [140, 80],
  origin: [44, 68],
  duration: 1.2,
  loop: false,
  fps: 30,
  bg: "ground",
  actor: 2,
  options: { seed: 2 },
};

const REST = { ...READY, ...BOW_REST };
const AIM = { ...REST, crouch: 4, lean: 2, fx: 18, fy: -26, sa: 0.1, bx: 10, by: -25, nocked: true, ffx: 11, fbx: -9 };
const DRAWN = { ...AIM, crouch: 5, fx: 18, bx: -3, by: -27, pull: true };
const LOOSED = { ...AIM, crouch: 4, lean: 3, fx: 19, bx: -9, by: -30, nocked: false, pull: false };
export const act = {
  target: false,
  poses: [
    [-0.2, REST],
    [-0.05, AIM],
    [0.12, DRAWN],
    [LOOSE, DRAWN],
    [LOOSE + 0.002, LOOSED, "snap"],
    [0.8, { ...LOOSED, bx: -6, by: -24 }],
    [1.05, REST],
    [1.2, REST],
  ],
  hits: [{ t: HIT, stop: 0.07, shake: 0.12, amp: 2, push: 2, straw: 12 }],
};

export const create = chain([
  { fx: arrow, t: LOOSE, until: HIT, x: (t) => START + (t - LOOSE) * SPEED, y: -26, wind: "#6cb82a", palette: ["#173a14", "#3f8a1e", "#a8e04a", "#e0ff8a"], steel: ["#173a14", "#3f8a1e", "#6cb82a", "#e0ff8a"] },
]);
