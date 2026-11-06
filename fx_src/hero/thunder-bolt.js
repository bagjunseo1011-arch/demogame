// A short-range take on moves/lightning-call for the battle stage: the target stands 60 px away.
import { chain, READY } from "../../core/index.js";
import * as strike from "../lightning/lightning-strike.js";
import { STAFF_REST } from "./_gear.js";

const BOLT = 0.76, TX = 62;

export const meta = {
  name: "Thunder bolt",
  desc: "The mage lifts the staff high, and on the downswing a thick bolt of lightning falls on the target.",
  tags: ["hero", "mage", "lightning", "spell", "strike", "one-shot"],
  size: [176, 150],
  origin: [46, 130],
  duration: 2.8,
  loop: false,
  fps: 30,
  bg: "ground",
  actor: 2,
  options: { seed: 1 },
};

const REST = { ...READY, ...STAFF_REST };
const UP = { ...REST, crouch: 1, lean: -2, fx: 4, fy: -42, sa: -1.5, bx: 8, by: -22 };
const DOWN = { ...REST, crouch: 5, lean: 5, fx: 19, fy: -24, sa: -0.3, bx: -6, by: -22, ffx: 12, fbx: -10, toeB: true };
export const act = {
  target: false,
  poses: [
    [0, REST],
    [0.26, UP],
    [BOLT - 0.04, { ...UP, y: -1, crouch: -1 }],
    [BOLT, DOWN, "snap"],
    [1.3, { ...DOWN, crouch: 3 }],
    [1.8, REST],
    [2.8, REST],
  ],
  hits: [{ t: BOLT, stop: 0.14, shake: 0.32, amp: 3, push: 2.8, straw: 24 }],
  dust: [{ t: BOLT, x: 14, n: 6, dir: 1 }],
};

export const create = chain([{ fx: strike, t: 0, x: TX }]);
