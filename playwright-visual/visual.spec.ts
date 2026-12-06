import { expect, test } from "@playwright/test";
import { resolve } from "node:path";

import { siteFromLighthouse, snapshotName } from "./pages";

const { paths } = siteFromLighthouse(
  resolve(process.env.VISUAL_LIGHTHOUSE_CONFIG ?? "lighthouserc.json"),
  "serve",
);

for (const path of paths) {
  test(path, async ({ page }) => {
    await page.goto(path, { waitUntil: "networkidle" });
    await page.evaluate(() => document.fonts.ready);
    await expect(page).toHaveScreenshot(snapshotName(path), {
      fullPage: true,
      mask: [page.locator("canvas, video, iframe")],
    });
  });
}
