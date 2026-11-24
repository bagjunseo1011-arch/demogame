// A burning rock streaks in and smashes into the floor in a fireball; it fades as the smoke starts to climb.
import * as base from "../fire/meteor.js";
import { trimmed } from "./_trim.js";

const fx = trimmed(base, 1.15, "A burning rock streaks in and smashes into the floor in a fireball; it fades as the smoke starts to climb.");
export const meta = { ...fx.meta, name: "meteor-short", tags: [...fx.meta.tags, "hero", "trimmed"] };
export const create = fx.create;
