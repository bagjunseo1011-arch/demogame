// A bolt of light drops like a hammer onto the mark in a white flash and fades with the sparks.
import * as base from "../holy/smite.js";
import { trimmed } from "./_trim.js";

const fx = trimmed(base, 1.0, "A bolt of light drops like a hammer onto the mark in a white flash and fades with the sparks.");
export const meta = { ...fx.meta, name: "smite-short", tags: [...fx.meta.tags, "hero", "trimmed"] };
export const create = fx.create;
