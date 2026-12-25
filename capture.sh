#!/usr/bin/env bash
set -euo pipefail
: "${CAPTURE_URL:?Set CAPTURE_URL to the exact preview URL}"
: "${CAPTURE_DIR:?Set CAPTURE_DIR for screenshot evidence}"
/usr/bin/time -p mkdir -p "$CAPTURE_DIR"
/usr/bin/time -p env CAPTURE_URL="$CAPTURE_URL" CAPTURE_DIR="$CAPTURE_DIR" node <<'NODE'
const { createRequire } = require('node:module');
const { join } = require('node:path');
const fs = require('node:fs');
const requirePlaywright = createRequire(join(process.env.HOME, '.local/share/omgithub-playwright/package.json'));
const { chromium } = requirePlaywright('playwright');
const url = process.env.CAPTURE_URL;
const output = process.env.CAPTURE_DIR;
const transient = new Set(['ECONNRESET','ECONNREFUSED','ETIMEDOUT','EAI_AGAIN','ENOTFOUND','ERR_NETWORK','ERR_TIMED_OUT']);
(async () => {
  let browser;
  try {
    browser = await chromium.launch({ executablePath: '/usr/bin/chromium', headless: true, timeout: 30000, args: ['--no-sandbox','--disable-dev-shm-usage'] });
    for (const [view, width, height] of [['desktop',1280,900],['mobile',390,844]]) {
      const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: 1 });
      const errors = [];
      page.on('pageerror', e => errors.push(e.message));
      const response = await page.goto(url, { waitUntil: 'load', timeout: 45000 });
      if (!response || !response.ok()) {
        const status = response?.status();
        const temporary = !response || [408,429,500,502,503,504].includes(status);
        const err = new Error(`Navigation failed (${status || 'no response'}) for ${url}`);
        err.exitCode = temporary ? 75 : 1;
        throw err;
      }
      await page.waitForSelector('body', { state: 'visible', timeout: 15000 });
      await page.waitForFunction(() => document.readyState === 'complete' && document.body && document.body.innerText.trim().length > 40, { timeout: 15000 });
      await page.waitForTimeout(900);
      if (errors.length) throw new Error(`Application rendering error: ${errors.join('; ')}`);
      const text = await page.locator('body').innerText();
      if (!text.includes('إيقاع الظلال') || !text.includes('الأثر الذي لا يمحى')) throw new Error('Expected rendered Arabic game content was not found.');
      await page.screenshot({ path: join(output, `final-${view}.png`), fullPage: true, timeout: 30000 });
      console.log(`Captured ${view} ${width}x${height}: ${join(output, `final-${view}.png`)}`);
      await page.close();
    }
  } catch (error) {
    console.error(error);
    if (!error.exitCode && (transient.has(error.cause?.code) || transient.has(error.code) || /browser.*(?:launch|executable)|Target closed/i.test(error.message))) error.exitCode = 75;
    process.exitCode = error.exitCode || 1;
  } finally {
    if (browser) await browser.close().catch(error => { console.error(error); process.exitCode ||= 75; });
  }
})();
NODE
