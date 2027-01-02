// Inlines the app's sprites from Resources/*.atlas as data URIs, so the
// bundle carries its own images. Output is gitignored; build reruns it.
import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const repo = join(here, "../../..");
const resources = join(repo, "Resources");
const out = join(here, "../src/generated");

const sizes = {};

function atlas(name, prefix, keep, rename = (key) => key) {
  const dir = join(resources, name);
  const entries = {};
  for (const file of readdirSync(dir).sort()) {
    if (!file.endsWith(".png") || !file.startsWith(prefix)) continue;
    const fileKey = file.slice(prefix.length, -4);
    if (!keep(fileKey)) continue;
    const key = rename(fileKey);
    const png = readFileSync(join(dir, file));
    sizes[prefix + key] = [png.readUInt32BE(16), png.readUInt32BE(20)];
    entries[key] = `data:image/png;base64,${png.toString("base64")}`;
  }
  return entries;
}

// Every atlas holds @1x and @2x files; the web pages take the @1x ones.
const oneX = (key) => !key.includes("@");

// The goods icons are hand-authored SVG (`scripts/art/goods_icons.py`, style B); the atlas PNGs are
// renders of it. Take the SVG itself, so an icon stays sharp at any size. Without python3, fall back
// to the @2x renders.
function goodsFromSvg() {
  const program = [
    "import json, sys",
    `sys.path.insert(0, ${JSON.stringify(join(repo, "scripts"))})`,
    "from art import goods_icons",
    "print(json.dumps(goods_icons.sources()))",
  ].join("\n");
  try {
    const sources = JSON.parse(execFileSync("python3", ["-I", "-c", program], { encoding: "utf8" }));
    return Object.fromEntries(
      Object.entries(sources)
        .sort(([a], [b]) => a.localeCompare(b))
        .map(([name, svg]) => [name.slice("good-".length), `data:image/svg+xml;base64,${Buffer.from(svg).toString("base64")}`]),
    );
  } catch (error) {
    console.warn(`gen-sprites: no SVG goods icons (${String(error.message).split("\n")[0]}); using the @2x renders`);
    return atlas("Kit.atlas", "good-", (key) => key.endsWith("@2x"), (key) => key.slice(0, -3));
  }
}
const goods = goodsFromSvg();

// The building status icons are hand-authored SVG too (`scripts/art/status_icons.py`, built on the
// goods icons), so they come the same way, with the same fallback to the @2x renders.
function statusFromSvg() {
  const program = [
    "import json, sys",
    `sys.path.insert(0, ${JSON.stringify(join(repo, "scripts"))})`,
    "from art import status_icons",
    "print(json.dumps(status_icons.sources()))",
  ].join("\n");
  try {
    const sources = JSON.parse(execFileSync("python3", ["-I", "-c", program], { encoding: "utf8" }));
    return Object.fromEntries(
      Object.entries(sources)
        .sort(([a], [b]) => a.localeCompare(b))
        .map(([name, svg]) => [name.slice("status-".length), `data:image/svg+xml;base64,${Buffer.from(svg).toString("base64")}`]),
    );
  } catch (error) {
    console.warn(`gen-sprites: no SVG status icons (${String(error.message).split("\n")[0]}); using the @2x renders`);
    return atlas("Kit.atlas", "status-", (key) => key.endsWith("@2x"), (key) => key.slice(0, -3));
  }
}
const status = statusFromSvg();

const cultureOrEra = /-(east-asian|mediterranean|middle-eastern|antiquity|renaissance|industrial|modern)$/;
const buildingBase = (key) =>
  !/-(constructing|operational)-\d$/.test(key) && !cultureOrEra.test(key) && !/-v\d$/.test(key) &&
  !/-c\d+$/.test(key) && // road connection tiles: the backdrop draws the base road
  !/-lights(-\d+)?$/.test(key); // night-lights masks are drawn over a building, not on their own
// Buildings take the @2x renders (a `2x` srcset shows them at their point size), so they stay sharp.
const twoX = (key) => key.endsWith("@2x");
const stem = (key) => key.slice(0, -"@2x".length);
const buildings = atlas("Kit.atlas", "building-", (key) => twoX(key) && buildingBase(stem(key)), stem);
// Winter's snow: an overlay the size of its sprite, laid over it.
const snow = atlas(
  "Snow.atlas",
  "building-",
  (key) => twoX(key) && stem(key).replace(/-snow$/, "") in buildings,
  (key) => stem(key).replace(/-snow$/, ""),
);
// The snow an animated building's overlay lacks over its still, laid over the overlay.
const snowPatches = atlas(
  "Snow.atlas",
  "building-",
  (key) => twoX(key) && stem(key).endsWith("-patch-snow") && stem(key).replace(/-patch-snow$/, "") in buildings,
  (key) => stem(key).replace(/-patch-snow$/, ""),
);
// Winter's frozen road takes the road's place rather than lying over it.
Object.assign(snow, atlas("SnowRoads.atlas", "building-", (key) => key === "road-winter@2x", () => "road"));
for (const key of Object.keys(buildings)) sizes[`building-${key}`] = sizes[`building-${key}`].map((px) => px / 2);
// Night lights: each lit building's first evening (`building-bakery-lights-0`), added over its sprite.
const lightsSuffix = "-lights-0";
const lights = atlas(
  "Kit.atlas",
  "building-",
  (key) => twoX(key) && stem(key).endsWith(lightsSuffix) && stem(key).slice(0, -lightsSuffix.length) in buildings,
  (key) => stem(key).slice(0, -lightsSuffix.length),
);
// A house's further looks (`house-v1`, `house-v2`). The atlas holds them only in the richer look; a
// missing one falls back to the first.
const looks = atlas(
  "Kit.atlas",
  "building-",
  (key) => twoX(key) && /-v\d$/.test(stem(key)) && stem(key).replace(/-v\d$/, "") in buildings,
  stem,
);
// Tree clumps and rock outcrops stand on grass as objects in a 144x132 cell; ground tiles are 64x32.
const isObject = (key) => /^(forest|mountain)-/.test(key);
// Ground tiles: the base looks, their grass variants and the shore transitions (seasonal sets
// included), without animation frames.
const terrain = atlas("Kit.atlas", "terrain-", (key) => oneX(key) && !isObject(key) && !/-\d$/.test(key));
// The sand and surf of winter are packed apart from the rest of the ground.
Object.assign(terrain, atlas("SnowShore.atlas", "terrain-", (key) => oneX(key) && !/-\d$/.test(key)));
const terrainObjects = atlas("Kit.atlas", "terrain-", (key) => oneX(key) && isObject(key));

// Decorations, and the winter twin that takes each one's place.
const decor = atlas("Decor.atlas", "decor-", twoX, stem);
const decorWinter = atlas("SnowDecor.atlas", "decor-", twoX, (key) => stem(key).replace(/-winter$/, ""));
// Each lamp's light is the same all year, and every frame of the fountain's water freezes to one picture.
const decorWithoutTwin = Object.keys(decor).filter((key) => !key.startsWith("lamp-light") && !(key.replace(/-operational-\d$/, "") in decorWinter));
if (decorWithoutTwin.length > 0) throw new Error(`gen-sprites: no winter twin for decor-${decorWithoutTwin.join(", decor-")}`);
const decorSizes = Object.fromEntries(Object.keys(decor).map((key) => [key, sizes[`decor-${key}`].map((px) => px / 2)]));

function emit(file, exportName, entries) {
  const body = Object.entries(entries)
    .map(([key, uri]) => `  ${JSON.stringify(key)}: ${JSON.stringify(uri)},`)
    .join("\n");
  const keys = Object.keys(entries).map((key) => JSON.stringify(key)).join(" | ");
  writeFileSync(
    join(out, file),
    `export type ${exportName}Key = ${keys};\nexport const ${exportName}: Record<${exportName}Key, string> = {\n${body}\n};\n`,
  );
}

mkdirSync(out, { recursive: true });
emit("goods.ts", "goodSprites", goods);
emit("status.ts", "statusSprites", status);
emit("buildings.ts", "buildingSprites", buildings);
emit("terrain.ts", "terrainSprites", terrain);
emit("terrainObjects.ts", "terrainObjectSprites", terrainObjects);
emit("decor.ts", "decorSprites", decor);
// The build tiles' pictures of decorations are the app's own HUD icons, which carry no ground shadow.
const iconArt = join(repo, "Packages/CityRender2D/Sources/CityRender2D/Resources/IconArt");
const decorIcons = Object.fromEntries(
  readdirSync(iconArt)
    .filter((file) => file.startsWith("decor-"))
    .sort()
    .map((file) => [file.slice("decor-".length, -4), `data:image/png;base64,${readFileSync(join(iconArt, file)).toString("base64")}`]),
);
emit("decorIcons.ts", "decorIcons", decorIcons);
emit("decorWinter.ts", "decorWinterSprites", decorWinter);
writeFileSync(
  join(out, "decorSizes.ts"),
  `import type { decorSpritesKey } from "./decor";\nexport const decorSizes: Record<decorSpritesKey, [number, number]> = ${JSON.stringify(decorSizes)};\n`,
);
const lightsBody = Object.entries(lights)
  .map(([key, uri]) => `  ${JSON.stringify(key)}: ${JSON.stringify(uri)},`)
  .join("\n");
writeFileSync(
  join(out, "lights.ts"),
  `import type { buildingSpritesKey } from "./buildings";\nexport const buildingLights: Partial<Record<buildingSpritesKey, string>> = {\n${lightsBody}\n};\n`,
);
const looksBody = Object.entries(looks)
  .map(([key, uri]) => `  ${JSON.stringify(key)}: ${JSON.stringify(uri)},`)
  .join("\n");
writeFileSync(join(out, "looks.ts"), `export const buildingLooks: Record<string, string> = {\n${looksBody}\n};\n`);
const snowBody = Object.entries(snow)
  .map(([key, uri]) => `  ${JSON.stringify(key)}: ${JSON.stringify(uri)},`)
  .join("\n");
writeFileSync(
  join(out, "snow.ts"),
  `import type { buildingSpritesKey } from "./buildings";\nexport const buildingSnow: Partial<Record<buildingSpritesKey, string>> = {\n${snowBody}\n};\n`,
);
const patchBody = Object.entries(snowPatches)
  .map(([key, uri]) => `  ${JSON.stringify(key)}: ${JSON.stringify(uri)},`)
  .join("\n");
writeFileSync(
  join(out, "snowPatches.ts"),
  `import type { buildingSpritesKey } from "./buildings";\nexport const buildingSnowPatches: Partial<Record<buildingSpritesKey, string>> = {\n${patchBody}\n};\n`,
);
const buildingSizes = Object.fromEntries(
  Object.keys(buildings).map((key) => [key, sizes[`building-${key}`]]),
);
writeFileSync(
  join(out, "buildingSizes.ts"),
  `import type { buildingSpritesKey } from "./buildings";\nexport const buildingSizes: Record<buildingSpritesKey, [number, number]> = ${JSON.stringify(buildingSizes)};\n`,
);

// A sprite can be wider than its footprint (room for its shadow), so the footprint comes from the
// brief that lists the sprite (`- Cell: 2×3 footprint`), not from the PNG's width.
const footprintOf = {};
const catalog = join(resources, "Sprites.style/catalog");
for (const file of readdirSync(catalog).filter((name) => name.endsWith(".md"))) {
  const text = readFileSync(join(catalog, file), "utf8");
  const cell = /^- Cell: (\d+)×(\d+) footprint/m.exec(text);
  if (!cell) continue;
  for (const [, name] of text.matchAll(/^- (?:\(\d+, *\d+\): )?`building-([a-z0-9-]+)`/gm)) {
    footprintOf[name] = [Number(cell[1]), Number(cell[2])];
  }
}
// Ruins come one per footprint and say it in their name (`ruins-3x3`); the plain `ruins` is the 2×2 one.
const named = (key) => /-(\d+)x(\d+)$/.exec(key)?.slice(1).map(Number);
const buildingFootprints = Object.fromEntries(
  Object.keys(buildings).map((key) => [key, named(key) ?? footprintOf[key] ?? [1, 1]]),
);
writeFileSync(
  join(out, "buildingFootprints.ts"),
  `import type { buildingSpritesKey } from "./buildings";\n// Footprint in tiles: [columns along x, rows along y].\nexport const buildingFootprints: Record<buildingSpritesKey, [number, number]> = ${JSON.stringify(buildingFootprints)};\n`,
);

// Figures, ships and effects, every animation frame: `walker-ne-0` … `walker-ne-7` become
// `walker-ne: [8 frames]`, with each cycle's frame size; `effect-fire-0` … `-2` the flames.
const unitFrames = {};
const unitSizes = {};
// Birds are packed apart from the kit, so the game draws them in one pass.
for (const folder of ["Kit.atlas", "Birds.atlas"]) {
  for (const file of readdirSync(join(resources, folder)).sort((a, b) => a.localeCompare(b, "en", { numeric: true }))) {
    const match = /^((?:walker|carrier|porter|animal|ship|effect|bird)-[a-z-]+)-(\d+)\.png$/.exec(file);
    if (!match) continue;
    const png = readFileSync(join(resources, folder, file));
    (unitFrames[match[1]] ??= [])[Number(match[2])] = `data:image/png;base64,${png.toString("base64")}`;
    unitSizes[match[1]] = [png.readUInt32BE(16), png.readUInt32BE(20)];
  }
}
const birdShadow = readFileSync(join(resources, "Birds.atlas", "bird-shadow.png"));
writeFileSync(
  join(out, "birdShadow.ts"),
  `export const birdShadowSprite = ${JSON.stringify(`data:image/png;base64,${birdShadow.toString("base64")}`)};\n`,
);
// No match would emit `export type unitSpritesKey = ;`, and a missing frame a hole in a cycle; stop with a reason.
if (Object.keys(unitFrames).length === 0) {
  throw new Error("gen-sprites: no walker, carrier, porter, animal or ship frames (`<name>-<n>.png`) in Resources/Kit.atlas");
}
for (const [cycle, frames] of Object.entries(unitFrames)) {
  const missing = Array.from(frames.keys()).filter((index) => frames[index] === undefined);
  if (missing.length > 0) throw new Error(`gen-sprites: ${cycle} is missing frame(s) ${missing.join(", ")} in Resources/Kit.atlas`);
}
writeFileSync(
  join(out, "units.ts"),
  `export type unitSpritesKey = ${Object.keys(unitFrames).map((key) => JSON.stringify(key)).join(" | ")};\n` +
    `export const unitSprites: Record<unitSpritesKey, string[]> = ${JSON.stringify(unitFrames)};\n` +
    `export const unitSizes: Record<unitSpritesKey, [number, number]> = ${JSON.stringify(unitSizes)};\n`,
);

// The app icon (`scripts/art/app_icon.py`): the gable house on its grass plot, at the macOS 256 px
// size, which carries its own rounded square.
const appIcon = readFileSync(join(repo, "Apps/CitybuilderMac/Assets.xcassets/AppIcon.appiconset/icon-256.png"));
writeFileSync(
  join(out, "brand.ts"),
  `export const appIconSprite = ${JSON.stringify(`data:image/png;base64,${appIcon.toString("base64")}`)};\n`,
);

console.log(
  `sprites: ${Object.keys(goods).length} goods, ${Object.keys(status).length} status icons, ` +
    `${Object.keys(buildings).length} buildings (${Object.keys(lights).length} lit, ${Object.keys(looks).length} further looks), ` +
    `${Object.keys(terrain).length} terrain tiles, ${Object.keys(terrainObjects).length} terrain objects, ` +
    `${Object.keys(decor).length} decorations, ` +
    `${Object.keys(unitFrames).length} unit cycles (${Object.values(unitFrames).reduce((sum, frames) => sum + frames.length, 0)} frames)`,
);
