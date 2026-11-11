// Cuts the six heroes out of fx_src/heroes_source.webp and snaps them to an art-pixel grid.
// Needs sharp (npm i sharp, outside this repo). node scripts/extract_heroes.cjs fx_src/heroes_source.webp assets/heroes 5
const sharp = require('sharp');
const fs = require('fs'), zlib = require('zlib');
function png(rgba, w, h) {
  const table = Array.from({ length: 256 }, (_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; });
  const crc = (b) => { let c = 0xffffffff; for (const v of b) c = table[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
  const chunk = (type, data) => { const t = Buffer.concat([Buffer.from(type), data]), len = Buffer.alloc(4), sum = Buffer.alloc(4); len.writeUInt32BE(data.length); sum.writeUInt32BE(crc(t)); return Buffer.concat([len, t, sum]); };
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 6;
  const rows = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) rgba.copy(rows, y * (w * 4 + 1) + 1, y * w * 4, (y + 1) * w * 4);
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(rows)), chunk('IEND', Buffer.alloc(0))]);
}
const SRC = process.argv[2], OUT = process.argv[3], CELL = +process.argv[4] || 5;
const boxes = {
  mage_f: [325, 45, 262, 274], mage_m: [660, 42, 325, 276],
  archer_f: [322, 385, 245, 248], archer_m: [662, 375, 262, 258],
  knight_f: [305, 698, 320, 248], knight_m: [632, 680, 382, 266],
};
(async () => {
  for (const [name, [left, top, width, height]] of Object.entries(boxes)) {
    const { data, info } = await sharp(SRC).extract({ left, top, width, height }).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
    const W = info.width, H = info.height;
    const px = (x, y) => [data[(y * W + x) * 4], data[(y * W + x) * 4 + 1], data[(y * W + x) * 4 + 2]];
    const alpha = (x, y) => data[(y * W + x) * 4 + 3];
    const bg = new Uint8Array(W * H);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const c = px(x, y);
      if (alpha(x, y) < 160) bg[y * W + x] = 1;
    }
    const aw = Math.floor(W / CELL), ah = Math.floor(H / CELL), out = Buffer.alloc(aw * ah * 4);
    for (let ay = 0; ay < ah; ay++) for (let ax = 0; ax < aw; ax++) {
      let n = 0, on = 0;
      const rs = [], gs = [], bs = [];
      for (let y = ay * CELL; y < (ay + 1) * CELL; y++) for (let x = ax * CELL; x < (ax + 1) * CELL; x++) {
        n++;
        if (bg[y * W + x]) continue;
        on++;
        const c = px(x, y); rs.push(c[0]); gs.push(c[1]); bs.push(c[2]);
      }
      if (on / n < 0.5) continue;
      const i = (ay * aw + ax) * 4, med = (a) => a.sort((p, q) => p - q)[a.length >> 1] & 0xf8;
      out[i] = med(rs); out[i + 1] = med(gs); out[i + 2] = med(bs); out[i + 3] = 255;
    }
    let x0 = aw, y0 = ah, x1 = -1, y1 = -1;
    for (let y = 0; y < ah; y++) for (let x = 0; x < aw; x++) if (out[(y * aw + x) * 4 + 3]) {
      x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y);
    }
    const cw = x1 - x0 + 1, ch = y1 - y0 + 1, crop = Buffer.alloc(cw * ch * 4);
    for (let y = 0; y < ch; y++) out.copy(crop, y * cw * 4, ((y + y0) * aw + x0) * 4, ((y + y0) * aw + x0 + cw) * 4);
    fs.writeFileSync(OUT + '/' + name + '.png', png(crop, cw, ch));
    console.log(name, x1 - x0 + 1, y1 - y0 + 1);
  }
})();
