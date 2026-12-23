import { chromium } from "playwright";
import { mkdirSync } from "node:fs";
import { spawn } from "node:child_process";

const outDir = "/tmp/arc-visual";
mkdirSync(outDir, { recursive: true });

const preview = spawn("npx", ["vite", "preview", "--host", "127.0.0.1", "--port", "4173"], {
  stdio: "pipe",
});

async function waitForServer() {
  for (let i = 0; i < 40; i++) {
    try {
      const res = await fetch("http://127.0.0.1:4173/");
      if (res.ok) return;
    } catch {
      /* retry */
    }
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error("preview server did not start");
}

const shots = [
  { name: "menu", path: "/?shot=menu" },
  { name: "play", path: "/?shot=play" },
  { name: "garage", path: "/?shot=garage" },
  { name: "wipeout", path: "/?shot=wipeout" },
];

const viewports = [
  { name: "portrait", width: 390, height: 844 },
  { name: "landscape", width: 1280, height: 720 },
];

try {
  await waitForServer();
  const browser = await chromium.launch();
  for (const vp of viewports) {
    const context = await browser.newContext({
      viewport: { width: vp.width, height: vp.height },
      deviceScaleFactor: 2,
    });
    const page = await context.newPage();
    for (const shot of shots) {
      await page.goto(`http://127.0.0.1:4173${shot.path}`, { waitUntil: "networkidle" });
      await page.waitForTimeout(shot.name === "play" ? 2100 : shot.name === "menu" ? 1400 : 700);
      const file = `${outDir}/${vp.name}-${shot.name}.png`;
      await page.screenshot({ path: file, fullPage: false });
      const box = await page.evaluate(() => ({
        innerW: window.innerWidth,
        innerH: window.innerHeight,
        canvasW: document.querySelector("canvas")?.clientWidth ?? 0,
        canvasH: document.querySelector("canvas")?.clientHeight ?? 0,
      }));
      if (box.canvasW !== box.innerW || box.canvasH !== box.innerH) {
        throw new Error(`Letterbox detected on ${vp.name}-${shot.name}: ${JSON.stringify(box)}`);
      }
      console.log("saved", file, box);
    }
    await context.close();
  }
  await browser.close();
} finally {
  preview.kill("SIGTERM");
  spawn("pkill", ["-f", "vite preview --host 127.0.0.1 --port 4173"]);
}
