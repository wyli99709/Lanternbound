// Run with Node.js 22+ and a local copy of PixelFX's src directory.
// The raw RGBA output is row-major and can be encoded as a PNG without filtering.
import { writeFile } from "node:fs/promises";
import { resolve, join } from "node:path";
import { pathToFileURL } from "node:url";

const [source, output] = process.argv.slice(2);
if (!source || !output) throw new Error("Usage: node bake_pixel_hit_fx.mjs <pixelfx/src> <output>");
const moduleUrl = (path) => pathToFileURL(resolve(source, path)).href;
const { createFrame, clearFrame, createFx, composite } = await import(moduleUrl("core/fx.js"));
const fps = 60;

for (const [name, file, width, height, x, y, cols, palette] of [
  ["light", "hit-spark", 136, 80, 44, 64, 8,
    ["#28040d", "#640c23", "#b01435", "#f3374a", "#ff6b68", "#ffc3aa", "#fff4e7"]],
  ["heavy", "crit-hit", 216, 136, 84, 106, 8,
    ["#21030d", "#48071c", "#7e0929", "#bd1237", "#f42043", "#ff5463", "#ffac98", "#fff4e5"]],
]) {
  const effect = await import(moduleUrl(`fx/impacts/${file}.js`));
  const fx = createFx(effect, { x, y, palette });
  const frame = createFrame(width, height);
  const pixels = new Uint8ClampedArray(width * height * 4);
  const count = Math.ceil(effect.meta.duration * fps);
  const atlasWidth = width * cols;
  const atlasHeight = height * Math.ceil(count / cols);
  const atlas = Buffer.alloc(atlasWidth * atlasHeight * 4);
  for (let index = 0; index < count; index++) {
    clearFrame(frame);
    fx.draw(frame);
    composite(frame, pixels, null);
    const offset = (Math.floor(index / cols) * height * atlasWidth + index % cols * width) * 4;
    for (let row = 0; row < height; row++) {
      atlas.set(pixels.subarray(row * width * 4, (row + 1) * width * 4), offset + row * atlasWidth * 4);
    }
    fx.update(1 / fps);
  }
  await writeFile(join(output, `${name}_${atlasWidth}x${atlasHeight}.rgba`), atlas);
  console.log(name, count, atlasWidth, atlasHeight);
}
