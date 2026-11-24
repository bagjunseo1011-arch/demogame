// The archer's rapid fire: three arrows loosed one after another, the last one lands the blow.
import { chain, READY } from "../../core/index.js";
import * as arrow from "../projectiles/arrow.js";
import { BOW_REST } from "./_gear.js";

const LOOSES = [0.33, 0.53, 0.73], FLY = 0.09, TX = 60, START = 26, SPEED = (TX - START) / FLY, HIT = LOOSES[2] + FLY;

export const meta = {
  name: "Arrow volley",
  desc: "Three quick draws and three arrows in a row, each a little higher than the last; the third one lands the blow.",
  tags: ["hero", "archer", "bow", "arrow", "volley", "one-shot"],
  size: [140, 80],
  origin: [44, 68],
  duration: 1.5,
  loop: false,
  fps: 30,
  bg: "ground",
  actor: 2,
  options: { seed: 4 },
};

const REST = { ...READY, ...BOW_REST };
const AIM = { ...REST, crouch: 3, lean: 1, fx: 18, fy: -28, sa: 0, bx: 10, by: -27, nocked: true, ffx: 11, fbx: -9 };
const DRAWN = { ...AIM, bx: -3, by: -29, pull: true };
const LOOSED = { ...AIM, lean: 2, bx: -9, by: -32, nocked: false, pull: false };
export const act = {
  target: false,
  poses: [
    [-0.2, REST],
    [0, AIM],
    ...LOOSES.flatMap((t) => [[t - 0.12, AIM], [t, DRAWN], [t + 0.002, LOOSED, "snap"]]),
    [1.2, REST],
    [1.5, REST],
  ],
  hits: [{ t: HIT, stop: 0.08, shake: 0.16, amp: 2, push: 2.4, straw: 14 }],
};

export const create = chain(LOOSES.map((t, i) => ({ fx: arrow, t, until: t + FLY, x: (u) => START + (u - t) * SPEED, y: -28 - i * 3, seed: 3 + i })));
