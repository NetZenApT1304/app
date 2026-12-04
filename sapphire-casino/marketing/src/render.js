// Renders each built HTML file to a PNG at its exact pixel size.
// Usage: node render.js <outDir>
const { chromium } = require('playwright');
const path = require('path');
const sizes = {
  icon: [512, 512],
  thumbnail_1_casino: [1920, 1080],
  thumbnail_2_pvp: [1920, 1080],
  thumbnail_3_vip: [1920, 1080],
};
(async () => {
  const out = process.argv[2];
  const browser = await chromium.launch();
  for (const [name, [w, h]] of Object.entries(sizes)) {
    const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
    await page.goto('file://' + path.join(__dirname, name + '.html'));
    await page.evaluate(() => document.fonts.ready);
    await page.locator('#art').screenshot({ path: path.join(out, name + '.png') });
    await page.close();
  }
  await browser.close();
  console.log('rendered');
})();
