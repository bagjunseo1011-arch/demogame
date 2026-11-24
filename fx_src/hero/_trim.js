// Shorter takes on library effects for the battle stage: play the effect, then let it fade out
// from `fadeAt` seconds, so its long smoke tail stays out of the app's sprite sheets.
import { createFx } from "../../core/index.js";

const FADE = 0.3;

export function trimmed(mod, fadeAt, desc) {
  const meta = { ...mod.meta, desc, duration: fadeAt + FADE + 0.1, actor: undefined };
  const create = (o) => {
    let inst = null, t = 0;
    const each = (p, layer) => {
      if (!inst || inst.done()) return;
      const { tx, ty, fx: sign, cs, sn, fade, lightK } = p;
      inst.options.x = tx;
      inst.options.y = ty;
      inst.options.flip = sign < 0;
      inst.draw(p.frame, layer);
      Object.assign(p, { tx, ty, fx: sign, cs, sn, fade, lightK });
    };
    return {
      update(dt) {
        t += dt;
        if (!inst) inst = createFx(mod, { seed: o.seed });
        else inst.update(dt);
        if (t >= fadeAt) inst.stop();
      },
      drawBack: (p) => each(p, "back"),
      draw: (p) => each(p, "front"),
    };
  };
  return { meta, create };
}
