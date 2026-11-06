// A short-range take on moves/arrow-shot for the battle stage: the target stands 60 px away.
import { chain, READY } from "../../core/index.js";
import * as arrow from "../projectiles/arrow.js";
import { BOW_REST } from "./_gear.js";

const LOOSE = 0.5, FLY = 0.1, HIT = LOOSE + FLY, TX = 60, START = 26, SPEED = (TX - START) / FLY;

export const meta = {
  name: "Bow shot",
  desc: "The archer raises the bow, draws to the cheek and looses: the string snaps forward and the arrow flies straight at the target.",
  tags: ["hero", "archer", "bow", "arrow", "projectile", "one-shot"],
  size: [132, 80],
  origin: [36, 68],
  duration: 1.4,
  loop: false,
  fps: 30,
  bg: "ground",
  actor: 2,
  options: { seed: 1 },
};

const REST = { ...READY, ...BOW_REST };
const AIM = { ...REST, crouch: 3, lean: 1, fx: 18, fy: -28, sa: 0, bx: 10, by: -27, nocked: true, ffx: 11, fbx: -9 };
const DRAWN = { ...AIM, crouch: 4, lean: -2, fx: 18, bx: -3, by: -29, pull: true };
const LOOSED = { ...AIM, crouch: 3, lean: 2, fx: 19, fy: -28, bx: -9, by: -32, nocked: false, pull: false };
export const act = {
  target: false,
  poses: [
    [-0.3, REST],
    [-0.08, AIM],
    [0.16, DRAWN],
    [LOOSE, { ...DRAWN, crouch: 4 }],
    [LOOSE + 0.002, LOOSED, "snap"],
    [0.9, { ...LOOSED, bx: -6, by: -25 }],
    [1.2, REST],
    [1.4, REST],
  ],
  hits: [{ t: HIT, stop: 0.07, shake: 0.12, amp: 2, push: 2.2, straw: 14 }],
};

export const create = chain([{ fx: arrow, t: LOOSE, until: HIT, x: (t) => START + (t - LOOSE) * SPEED, y: -28 }]);
