// Hiyori | clear edition. No external packages, no input bitmap.
// Usage: node render-wallpaper.cjs all 2560 1600 dest
//        node render-wallpaper.cjs Kokage 5120 3200 dest
//        node render-wallpaper.cjs all 3840 2160 dest --plasma
'use strict';
const fs = require('node:fs'),
  path = require('node:path'),
  z = require('node:zlib');
const [theme, sw, sh, out, layout] = process.argv.slice(2);
const W = Number(sw),
  H = Number(sh);
const themes = {
  // Top left, sky, shade, horizon, reflected light, sun
  Sky: ['98c9fc c8e4ff b5d7fb fff0da e5f1ff ffffff', '08132d 1c3764 122346 364c80 305193 6789cc'],
  Sakura: [
    'ffc6d7 f3ddff edc7ea fff1e7 fbe4ed fffbfd',
    '210f28 461a40 30162e 81375c 703259 a44c7a',
  ],
  Mist: ['cbd5df e6edf1 bccad6 d8dfe6 f2f4f6 fdfdfb', '101318 242a32 191f26 38414b 323e4f 4b5b70'],
  Matcha: [
    'bddfc6 e2f0d5 badcc9 d3e7d0 e7f1db fffff2',
    '091c16 163826 0a2119 2d5847 254936 40765a',
  ],
  Sunset: [
    'd0c3fa ffc4ca e4abd3 ffc292 ffd4c0 fff3ce',
    '170e2c 52204e 351938 a7413e 813449 c36847',
  ],
  Kokage: [
    'dceaf9 f1f5fb d0e4fa c7dff7 eff6fe fffbf9',
    '081225 152b48 091427 081426 101f37 365778',
  ],
};
if (
  !out ||
  ![W, H].every((n) => Number.isInteger(n) && n >= 160 && n <= 8192) ||
  !['all', ...Object.keys(themes)].includes(theme)
)
  throw Error('Invalid theme or dimensions');
const sat = (t) => Math.min(1, Math.max(0, t)),
  ease = (t) => t * t * (3 - 2 * t);
const rgb = (s) => [0, 2, 4].map((i) => parseInt(s.slice(i, i + 2), 16));
const crcTable = Array.from({ length: 256 }, (_, n) => {
  for (let i = 0; i < 8; i++) n = (n >>> 1) ^ (n & 1 ? 0xedb88320 : 0);
  return n >>> 0;
});
function chunk(type, bytes) {
  const b = Buffer.alloc(bytes.length + 12);
  b.writeUInt32BE(bytes.length, 0);
  b.write(type, 4);
  bytes.copy(b, 8);
  let crc = -1;
  for (let i = 4; i < b.length - 4; i++) crc = (crc >>> 8) ^ crcTable[(crc ^ b[i]) & 255];
  b.writeUInt32BE(~crc >>> 0, b.length - 4);
  return b;
}
function save(file, pixels) {
  const hdr = Buffer.alloc(13);
  hdr.writeUInt32BE(W);
  hdr.writeUInt32BE(H, 4);
  hdr[8] = 8;
  hdr[9] = 2;
  // PNG Sub predictor. The dither is decorrelated but repeats on an 8x8 cell.
  for (let y = 0; y < H; y++) {
    const p = y * (W * 3 + 1);
    pixels[p] = 1;
    for (let k = p + W * 3; k >= p + 4; k--) pixels[k] -= pixels[k - 3];
  }
  const png = Buffer.concat([
    Buffer.from('89504e470d0a1a0a', 'hex'),
    chunk('IHDR', hdr),
    chunk('sRGB', Buffer.from([0])),
    chunk('IDAT', z.deflateSync(pixels, { level: 6 })),
    chunk('IEND', Buffer.alloc(0)),
  ]);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, png);
  console.log(file, png.length);
}
// Equal, neutral thresholds in all three channels. No added chromatic noise.
const dither = Float32Array.from(
  [
    0, 48, 12, 60, 3, 51, 15, 63, 32, 16, 44, 28, 35, 19, 47, 31, 8, 56, 4, 52, 11, 59, 7, 55, 40,
    24, 36, 20, 43, 27, 39, 23, 2, 50, 14, 62, 1, 49, 13, 61, 34, 18, 46, 30, 33, 17, 45, 29, 10,
    58, 6, 54, 9, 57, 5, 53, 42, 26, 38, 22, 41, 25, 37, 21,
  ],
  (n) => (n + 0.5) / 64,
);
const scale = W / 1600,
  off = (H / scale - 1000) * 0.46;
// The drawing uses logical coordinates. Only the upper right carries foliage.
function botany() {
  const alpha = new Float32Array(W * H);
  function paint(i, a) {
    alpha[i] = Math.max(alpha[i] * 0.93, a);
  }
  function stem(xa, ya, xb, yb, xc, yc, xd, yd, r0, r1) {
    function point(t) {
      const u = 1 - t;
      return [
        u * u * u * xa + 3 * u * u * t * xb + 3 * t * t * u * xc + t * t * t * xd,
        u * u * u * ya + 3 * u * u * t * yb + 3 * t * t * u * yc + t * t * t * yd,
      ];
    }
    // Distance to a curved, tapered stem, antialias at the target pixel size.
    let [x0, y0] = point(0);
    for (let k = 1; k <= 64; k++) {
      const [x1, y1] = point(k / 64),
        dx = x1 - x0,
        dy = y1 - y0,
        l = dx * dx + dy * dy;
      const margin = Math.max(r1, r0) + 2 / scale;
      const left = Math.max(0, Math.floor((Math.min(x0, x1) - margin) * scale)),
        right = Math.min(W, Math.ceil((Math.max(x0, x1) + margin) * scale));
      for (
        let j = Math.max(0, Math.floor((Math.min(y0, y1) - margin + off) * scale));
        j < Math.min(H, (Math.max(y0, y1) + margin + off) * scale);
        j++
      ) {
        const v = (j + 0.5) / scale - off - y0;
        for (let i = left; i < right; i++) {
          const u = (i + 0.5) / scale - x0,
            t = sat((u * dx + v * dy) / l);
          const d = Math.sqrt((u - t * dx) ** 2 + (v - t * dy) ** 2),
            radius = r0 + ((r1 - r0) * (k - 1 + t)) / 64;
          const q = j * W + i;
          alpha[q] = Math.max(alpha[q], 0.249 * sat(0.5 + ((radius - d) * scale) / 1.25));
        }
      }
      x0 = x1;
      y0 = y1;
    }
  }
  function leaf(x, y, tx, ty, width, bend, density, skew = 0) {
    const dx = tx - x,
      dy = ty - y,
      len = Math.hypot(dx, dy),
      cs = dx / len,
      sn = dy / len;
    const margin = width * 0.65 + Math.abs(bend) + 2;
    const left = Math.max(0, Math.floor((Math.min(x, tx) - margin) * scale)),
      right = Math.min(W, Math.ceil((Math.max(x, tx) + margin) * scale));
    for (
      let j = Math.max(0, Math.floor((Math.min(y, ty) - margin + off) * scale));
      j < Math.min(H, (Math.max(y, ty) + margin + off) * scale);
      j++
    ) {
      const v = (j + 0.5) / scale - off - y;
      for (let i = left; i < right; i++) {
        const u = (i + 0.5) / scale - x,
          t = (u * cs + v * sn) / len;
        if (t <= 0 || t >= 1) continue;
        const s = 4 * t * (1 - t),
          mid = s * (bend + (t - 0.5) * width * 0.15),
          r = v * cs - u * sn - mid;
        const half = width * 0.5 * s * (0.67 + 0.33 * s) * (1 + skew * (t - 0.5));
        const edge = half - Math.abs(r);
        if (edge < -1.25 / scale) continue;
        const a = ease(sat(0.5 + (edge * scale) / 1.8));
        const fold = 0.92 + 0.08 * sat(0.5 - r * 0.6) + 0.11 * (r / Math.max(1, half)) ** 2;
        const vein = 0.1 * sat(1 - Math.abs(r) * 1.25) * (1 - t);
        paint(j * W + i, a * density * (fold + vein) * (1.13 - 0.27 * t));
      }
    }
  }
  stem(1660, -22, 1540, 14, 1470, 95, 1340, 159, 5, 2.35);
  stem(1340, 159, 1277, 198, 1248, 245, 1165, 273, 2.35, 1.95);
  stem(1165, 273, 1104, 290, 1074, 328, 995, 345, 1.95, 1.55);
  stem(995, 345, 910, 358, 907, 382, 838, 390, 1.55, 0.82);
  stem(1267.6, 214, 1212, 275, 1202, 355, 1108, 439, 1.8, 1.38);
  stem(1108, 439, 1043, 494, 992, 517, 962, 607, 1.38, 0.65);
  stem(1489.1, 67.9, 1478, 73, 1466, 57, 1450, 57, 1.8, 0.75);
  stem(1459.2, 88.2, 1448, 109, 1430, 122, 1426, 141, 1.65, 0.95);
  stem(1340, 159, 1322, 165, 1313, 154, 1300, 152, 1.6, 1);
  stem(1252, 233, 1248, 254, 1256, 264, 1265, 271, 1.6, 0.7);
  stem(1220.5, 284.5, 1217, 301, 1222, 313, 1224, 317, 1.5, 0.75);
  stem(1165, 273, 1149, 278, 1139, 268, 1124, 259, 1.55, 0.7);
  stem(1108.9, 296.8, 1091, 310, 1084, 324, 1079, 340, 1.35, 0.7);
  stem(995, 345, 974, 351, 969, 339, 952, 332, 1.45, 0.72);
  stem(1021.9, 509.9, 1011, 520, 990, 512, 979, 523, 1.3, 0.6);
  stem(1145.1, 401.5, 1129, 427, 1135, 432, 1137, 450, 1.3, 0.65);
  stem(879.7, 381.4, 863, 389, 865, 405, 855, 414, 1.2, 0.65);
  leaf(1462, 57, 1292, 66, 45, 5, 0.17, -0.3);
  leaf(1459, 88.2, 1517, 241, 55, -10, 0.15, 0.05);
  leaf(1429, 127, 1356, 259, 49, 9, 0.22, -0.08);
  leaf(1320, 158, 1124, 145, 58, 6, 0.19, -0.1);
  leaf(1258, 264, 1412, 393, 65, -9, 0.25, 0.18);
  leaf(1221, 309, 1264, 467, 57, 6, 0.19, -0.3);
  leaf(1147, 273, 944, 232, 62, 8, 0.22, -0.2);
  leaf(1086, 324, 988, 484, 64, -1, 0.24, 0.05);
  leaf(976, 342, 784, 280, 60, 3, 0.26, -0.2);
  leaf(845, 389, 664, 349, 49, 3, 0.18, 0.12);
  leaf(867, 389, 754, 557, 65, 10, 0.23, 0.1);
  leaf(1134, 427, 1169, 626, 70, 7, 0.27, -0.16);
  leaf(1006, 514, 858, 596, 45, 10, 0.19, 0.15);
  leaf(962, 605, 994, 745, 49, 1, 0.24, -0.08);
  return alpha;
}
const leafMask = theme === 'all' || theme === 'Kokage' ? botany() : null;
for (const name of theme === 'all' ? Object.keys(themes) : [theme]) {
  for (const mode of ['light', 'dark']) {
    const night = mode === 'dark',
      leaves = name === 'Kokage';
    const file =
      layout === '--plasma'
        ? path.join(
            out,
            'Hiyori-' + name,
            'contents',
            night ? 'images_dark' : 'images',
            W + 'x' + H + '.png',
          )
        : path.join(out, name.toLowerCase() + '-' + mode + '.png');
    const palette = themes[name][+night].split(' ').map(rgb);
    const [nw, ne, sw, se, haze, shine] = palette;
    const ink = night ? [1, 7, 20] : [37, 96, 148];
    const pixels = Buffer.alloc((W * 3 + 1) * H);
    const smooth = new Float64Array(W);
    for (let i = 0; i < W; i++) smooth[i] = ease((i + 0.5) / W);
    for (let j = 0; j < H; j++) {
      const y = (j + 0.5) / H,
        b = ease(y);
      let p = j * (W * 3 + 1) + 1;
      for (let i = 0; i < W; i++) {
        const x = (i + 0.5) / W,
          a = smooth[i];
        const v = leaves ? x - 0.51 : x - 0.28,
          u = leaves ? y - 0.335 : y - 0.31;
        const h = leaves ? x - 0.62 : x - 0.75,
          k = leaves ? y - 0.28 : y - 0.68;
        const c = ease(sat(1 - (v + 0.23 * u) ** 2 * 2.3 - u * u * 1.65)) * (leaves ? 0.66 : 0.53);
        const d = ease(sat(1 - (h + 0.24 * k) ** 2 * 2.25 - k * k * 2.36)) * (night ? 0.23 : 0.45);
        const e = leaves
          ? ease(sat(1 - ((x - (night ? 0.62 : 0.49)) ** 2 * 3.2 + (y - 0.34) ** 2 * 2.36))) *
            (night ? 0.39 : 0.79)
          : 0;
        const shade = leaves ? leafMask[j * W + i] * (night ? 1.91 : 0.91) : 0;
        const threshold = dither[((j & 7) << 3) + (i & 7)];
        for (let q = 0; q < 3; q++) {
          const top = nw[q] + (ne[q] - nw[q]) * a,
            low = sw[q] + (se[q] - sw[q]) * a;
          let tone = top + (low - top) * b;
          tone += (haze[q] - tone) * c;
          tone += (shine[q] - tone) * d;
          tone += (shine[q] - tone) * e;
          tone += (ink[q] - tone) * shade;
          pixels[p++] = Math.max(0, Math.min(255, tone + threshold));
        }
      }
    }
    save(file, pixels);
  }
}
