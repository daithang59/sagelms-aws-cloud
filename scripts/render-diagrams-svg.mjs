// Renders all docs/architecture/0*.drawio files into standalone Vector .svg
// (in docs/architecture/svg/) and optional .png visual-check snapshots using Playwright + draw.io viewer.
import { readdir, readFile, writeFile, mkdir } from 'node:fs/promises';
import { join, dirname, basename } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import http from 'node:http';

const __dirname = dirname(fileURLToPath(import.meta.url));
const repoRoot = join(__dirname, '..');
const require = createRequire(import.meta.url);

let chromium;
const candidates = [
  'playwright',
  'C:/Users/THANG/docvault-devsecops/node_modules/.pnpm/playwright@1.60.0/node_modules/playwright/index.js',
];
for (const c of candidates) {
  try {
    ({ chromium } = require(c));
    break;
  } catch {
    // try next
  }
}
if (!chromium) {
  throw new Error('Playwright not found. Install playwright or set NODE_PATH.');
}

const ARCH_DIR = join(repoRoot, 'docs/architecture');
const SVG_DIR = join(ARCH_DIR, 'svg');
const PNG_DIR = process.argv[2] || '';

async function main() {
  await mkdir(SVG_DIR, { recursive: true });
  if (PNG_DIR) await mkdir(PNG_DIR, { recursive: true });

  const files = (await readdir(ARCH_DIR))
    .filter((f) => /^0[1-9]-.*\.drawio$/.test(f))
    .sort();

  if (files.length === 0) {
    throw new Error(`No 01..09 .drawio files found in ${ARCH_DIR}`);
  }

  let currentHtml = '';
  const server = http.createServer((req, res) => {
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    res.end(currentHtml);
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();
  const baseUrl = `http://127.0.0.1:${port}/`;

  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 2200, height: 1500 }, deviceScaleFactor: 2 });

  try {
    for (const file of files) {
      const xml = await readFile(join(ARCH_DIR, file), 'utf8');
      const stem = basename(file, '.drawio');
      const cfg = JSON.stringify({ highlight: '#0000ff', nav: false, resize: true, xml });
      const esc = cfg
        .replace(/&/g, '&amp;')
        .replace(/"/g, '&quot;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;');

      currentHtml = `<!doctype html>
<html>
<head><meta charset="utf-8"><style>html,body{margin:0;padding:12px;background:#fff;}</style></head>
<body>
  <div class="mxgraph" style="max-width:100%;" data-mxgraph="${esc}"></div>
  <script src="https://viewer.diagrams.net/js/viewer-static.min.js"></script>
</body>
</html>`;

      await page.goto(`${baseUrl}?f=${encodeURIComponent(stem)}`, { waitUntil: 'networkidle' });
      await page.waitForFunction(() => {
        const s = document.querySelector('svg');
        return s && s.getBoundingClientRect().width > 100 && s.innerHTML.length > 500;
      }, { timeout: 30000 });
      await page.waitForTimeout(500);

      const svgResult = await page.evaluate(() => {
        const svg = document.querySelector('.mxgraph svg') || document.querySelector('svg');
        if (!svg) return null;

        const rect = svg.getBoundingClientRect();
        const vw = Math.ceil(rect.width);
        const vh = Math.ceil(rect.height);

        const clone = svg.cloneNode(true);
        clone.setAttribute('xmlns', 'http://www.w3.org/2000/svg');
        clone.setAttribute('xmlns:xlink', 'http://www.w3.org/1999/xlink');
        clone.setAttribute('xmlns:xhtml', 'http://www.w3.org/1999/xhtml');
        clone.setAttribute('viewBox', `0 0 ${vw} ${vh}`);
        clone.setAttribute('width', String(vw));
        clone.setAttribute('height', String(vh));
        clone.removeAttribute('style');
        clone.setAttribute('style', 'background-color: #ffffff; max-width: 100%; height: auto;');

        const bg = document.createElementNS('http://www.w3.org/2000/svg', 'rect');
        bg.setAttribute('x', '0');
        bg.setAttribute('y', '0');
        bg.setAttribute('width', String(vw));
        bg.setAttribute('height', String(vh));
        bg.setAttribute('fill', '#ffffff');
        clone.insertBefore(bg, clone.firstChild);

        clone.querySelectorAll('[style*="cursor"]').forEach((el) => {
          el.style.cursor = 'default';
        });

        return {
          svgText: new XMLSerializer().serializeToString(clone),
          width: vw,
          height: vh,
        };
      });

      if (!svgResult) {
        throw new Error(`Failed to extract SVG for ${file}`);
      }

      const svgPath = join(SVG_DIR, `${stem}.svg`);
      await writeFile(svgPath, svgResult.svgText, 'utf8');

      if (PNG_DIR) {
        const previewPage = await browser.newPage({
          viewport: { width: Math.min(2400, svgResult.width + 40), height: Math.min(1800, svgResult.height + 40) },
          deviceScaleFactor: 2,
        });
        await previewPage.setContent(`<!doctype html><html><body style="margin:0;padding:8px;background:#fff;">${svgResult.svgText}</body></html>`);
        const svgEl = await previewPage.$('svg');
        await svgEl.screenshot({ path: join(PNG_DIR, `${stem}.png`) });
        await previewPage.close();
      }

      console.log(`Rendered ${file} -> ${stem}.svg (${svgResult.width}x${svgResult.height}, ${(svgResult.svgText.length / 1024).toFixed(1)} KB)`);
    }
  } finally {
    await browser.close();
    server.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
