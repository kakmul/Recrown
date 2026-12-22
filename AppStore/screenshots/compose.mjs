// Builds the keyword-led App Store screenshots (v2) from the phone pictures in en-US/. Where those still
// show the 3D version of the app, `screen` lays a newer capture from captures/ inside the same phone.
// Run from this folder: node compose.mjs, or node compose.mjs 04 05 for some of them (needs Google Chrome and web/node_modules/sharp)
import { execFile } from "node:child_process";
import { mkdir, mkdtemp, rm, writeFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { promisify } from "node:util";

const here = path.dirname(fileURLToPath(import.meta.url));
const sharp = createRequire(path.join(here, "../../web/package.json"))("sharp");
const run = promisify(execFile);
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";

// `pop` lifts one card out of the picture the screen comes from: x, y, w, h in it, then its new top and width. `round` is its corner.
const shots = [
  { file: "01-hair-loss-tracker", from: "01-3d-model", screen: "scan-detail", title: ["Track hair loss,", "photo by photo"], sub: "Five angles in every scan", note: "Example images" },
  { file: "02-hair-growth-photos", from: "02-compare", title: ["Hair growth photos,", "then and now"], sub: "Your own photos, not a score", note: "Example images" },
  { file: "03-hair-scan", from: "03-five-photos", screen: "scan-intro", title: ["A guided hair scan,", "every angle"], sub: "Front, sides, top and back" },
  { file: "04-routine-calendar", from: "04-routine", title: ["Minoxidil routine", "and hair calendar"], sub: "Tick it off, see your streak", note: "Example data", pop: [186, 1186, 948, 494, 1160, 1210] },
  { file: "05-progress-photos", from: "05-progress", title: ["Hairline and crown", "progress photos"], sub: "Every scan dated, from day one", note: "Example images", pop: [187, 1132, 946, 932, 1085, 1160] },
  { file: "06-hair-journal", from: "06-schedule", screen: "home", title: ["Your hair journal,", "on a schedule"], sub: "Every 2 weeks, 1 month or 3 months", note: "Example images", pop: [76, 651, 1108, 741, 1120, 1190], round: 98 },
  { file: "07-no-account", from: "07-no-account", screen: "profile-data", title: ["No account. No ads.", "No invites."], sub: "Your record is stored on your iPhone" },
];

const page = (s) => {
  const src = pathToFileURL(path.join(here, "en-US", `${s.from}.png`)).href;
  // The captures are 1260 pixels wide, the pictures in en-US/ 1320.
  const screen = s.screen && pathToFileURL(path.join(here, "captures", `${s.screen}.png`)).href;
  const pop = s.pop && (() => {
    const [x, y, w, h, top, width] = s.pop;
    const k = width / w;
    return `<div class="pop" style="left:${(1320 - width) / 2}px;top:${top}px;width:${width}px;height:${h * k}px;border-radius:${s.round || 76}px;background:url('${screen || src}') ${-x * k}px ${-y * k}px/${(screen ? 1260 : 1320) * k}px auto"></div>`;
  })();
  return `<!doctype html><meta charset="utf-8"><style>
@font-face{font-family:NY;src:url(file:///System/Library/Fonts/NewYork.ttf);font-weight:400 1000}
*{margin:0;box-sizing:border-box}
body{width:1320px;height:2868px;overflow:hidden;position:relative;text-align:center;color:#f5efe3;
 background:radial-gradient(ellipse 1150px 1250px at 50% 21%,#22604f 0%,#1a4a3d 38%,rgb(17 45 37 / 0) 100%),linear-gradient(#143329,#0b1d18 72%)}
h1{position:absolute;top:112px;left:0;width:100%;font:620 142px/150px NY,serif;letter-spacing:-.028em;font-optical-sizing:auto}
p{position:absolute;left:0;width:100%;top:444px;font:600 54px/64px -apple-system,system-ui;letter-spacing:-.012em;color:#edbf62}
small{position:absolute;left:0;width:100%;top:520px;font:500 32px/40px -apple-system,system-ui;color:#a9bbb1}
.phone{position:absolute;left:102px;top:606px;width:1116px;height:2262px;border-radius:168px 168px 0 0;background:url('${src}') -102px -606px/1320px auto;box-shadow:0 0 90px rgb(0 0 0/.35)}
.screen{position:absolute;left:126px;top:630px;width:1068px;height:2238px;border-radius:146px 146px 0 0;background:url('${screen}') 0 0/1068px auto}
.pop{position:absolute;box-shadow:0 34px 90px rgb(0 0 0/.42),0 4px 18px rgb(0 0 0/.22)}
</style><h1>${s.title.join("<br>")}</h1><p>${s.sub}</p>${s.note ? `<small>${s.note}</small>` : ""}<div class="phone"></div>${screen ? '<div class="screen"></div>' : ""}${pop || ""}`;
};

const work = await mkdtemp(path.join(tmpdir(), "recrown-shots-"));
const large = path.join(here, "en-US-v2");
const medium = path.join(here, "en-US-v2-medium");
await Promise.all([mkdir(large, { recursive: true }), mkdir(medium, { recursive: true })]);

async function make(s) {
  const html = path.join(work, `${s.file}.html`);
  const raw = path.join(work, `${s.file}.png`);
  await writeFile(html, page(s));
  await run(CHROME, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files", "--force-device-scale-factor=1",
    `--user-data-dir=${path.join(work, s.file)}`, "--window-size=1320,2868", "--virtual-time-budget=4000", `--screenshot=${raw}`, pathToFileURL(html).href], { timeout: 45000 });
  // The App Store refuses pictures with transparency.
  const flat = sharp(raw).removeAlpha().toColourspace("srgb");
  await flat.clone().png().toFile(path.join(large, `${s.file}.png`));
  await flat.clone().resize(1206, 2622, { fit: "fill" }).png().toFile(path.join(medium, `${s.file}-medium.png`));
  console.log("made", s.file);
}
const only = process.argv.slice(2);
const todo = shots.filter((s) => !only.length || only.some((n) => s.file.startsWith(n)));
for (let i = 0; i < todo.length; i += 3) await Promise.all(todo.slice(i, i + 3).map(make));
await rm(work, { recursive: true, force: true });
