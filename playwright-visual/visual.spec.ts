import { expect, test } from "@playwright/test";
import { resolve } from "node:path";

import { fixedTime, siteFromLighthouse, snapshotName } from "./pages";

const { paths } = siteFromLighthouse(
  resolve(process.env.VISUAL_LIGHTHOUSE_CONFIG ?? "lighthouserc.json"),
  "serve",
);
const clock = fixedTime(process.env.VISUAL_CLOCK);

for (const path of paths) {
  test(path, async ({ page }) => {
    if (clock) await page.clock.setFixedTime(clock);
    await page.goto(path, { waitUntil: "networkidle" });
    await page.evaluate(() => document.fonts.ready);
    await expect(page).toHaveScreenshot(snapshotName(path), {
      fullPage: true,
      mask: [page.locator("canvas, video, iframe")],
    });
  });
}
