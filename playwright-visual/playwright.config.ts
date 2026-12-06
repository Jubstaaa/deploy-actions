import { defineConfig, devices } from "@playwright/test";
import { resolve } from "node:path";

import { siteFromLighthouse } from "./pages";

const env = process.env;
const site = siteFromLighthouse(
  resolve(env.VISUAL_LIGHTHOUSE_CONFIG ?? "lighthouserc.json"),
  resolve(import.meta.dirname, "node_modules/.bin/serve"),
);

export default defineConfig({
  testDir: ".",
  testMatch: "visual.spec.ts",
  forbidOnly: true,
  fullyParallel: true,
  retries: 0,
  reporter: [["list"], ["html", { open: "never" }]],
  snapshotPathTemplate: `${resolve(env.VISUAL_SNAPSHOT_DIR ?? "visual-snapshots")}/{projectName}/{arg}{ext}`,
  updateSnapshots: env.VISUAL_UPDATE === "true" ? "all" : "none",
  expect: {
    toHaveScreenshot: { animations: "disabled", caret: "hide", scale: "css" },
  },
  use: {
    baseURL: site.baseURL,
    colorScheme: "light",
    locale: "en-US",
    reducedMotion: "reduce",
    timezoneId: "UTC",
  },
  projects: [
    { name: "desktop", use: { ...devices["Desktop Chrome"] } },
    { name: "mobile", use: { ...devices["Pixel 7"] } },
  ],
  webServer: {
    command: site.command,
    cwd: site.cwd,
    url: site.baseURL,
    reuseExistingServer: false,
    timeout: 120_000,
  },
});
