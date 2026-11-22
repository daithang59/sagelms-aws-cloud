// Generates docs/CLOUD_FRESHER_INTERVIEW_GUIDE.pdf from docs/CLOUD_FRESHER_INTERVIEW_GUIDE.md
// - Inlines all Vector .svg diagrams (both new AWS-stencil SVGs and Mermaid SVGs) and embeds PNG images as data URIs
// - Forces all <details> blocks open for print/PDF readability
// - Generates A4 PDF with clickable TOC, PDF Outline/Bookmarks (outline: true), and strict pre-flight checks
import { fileURLToPath } from 'node:url';
import { dirname, join, resolve, extname } from 'node:path';
import { readFile, access, stat } from 'node:fs/promises';
import { createRequire } from 'node:module';

const __dirname = dirname(fileURLToPath(import.meta.url));
const repoRoot = join(__dirname, '..');
const require = createRequire(import.meta.url);

function loadDep(names) {
  for (const name of names) {
    try {
      return require(name);
    } catch {
      // try next
    }
  }
  throw new Error(`Could not resolve dependency from: ${names.join(', ')}`);
}

const { marked } = loadDep([
  'marked',
  'C:/Users/THANG/docvault-devsecops/node_modules/.pnpm/marked@15.0.12/node_modules/marked/lib/marked.cjs',
]);
const { chromium } = loadDep([
  'playwright',
  'C:/Users/THANG/docvault-devsecops/node_modules/.pnpm/playwright@1.60.0/node_modules/playwright/index.js',
]);

const MD_PATH = join(repoRoot, 'docs/CLOUD_FRESHER_INTERVIEW_GUIDE.md');
const PDF_PATH = join(repoRoot, 'docs/CLOUD_FRESHER_INTERVIEW_GUIDE.pdf');
const MD_DIR = dirname(MD_PATH);

function stripCodeBlocks(md) {
  return md.replace(/```[\s\S]*?```/g, '').replace(/`[^`\n]+`/g, '');
}

async function runPreflightChecks(md) {
  const errors = [];

  if (md.includes('\uFFFD')) {
    errors.push('Found Unicode replacement character (U+FFFD) in Markdown.');
  }
  const mojibakeMatch = md.match(/Ã[\x80-\xBF]|Ä[\x80-\xBF]|á»[\x80-\xBF]|Æ°/);
  if (mojibakeMatch) {
    errors.push(`Possible Vietnamese mojibake detected: "${mojibakeMatch[0]}"`);
  }

  const prose = stripCodeBlocks(md);
  const slangMatch = prose.match(/(?:^|\s)ní(?:[\s,.:;!?]|$)/i);
  if (slangMatch) {
    errors.push(`Informal slang "ní" detected in prose: "${slangMatch[0].trim()}"`);
  }

  const latexPatterns = [
    { name: 'display math $$', re: /\$\$[\s\S]+?\$\$/ },
    { name: 'LaTeX command', re: /\\(?:frac|times|cdot|le|ge|leq|geq|approx|rightarrow|leftrightarrow|sum|sqrt|text|mathbf|mathrm)\b/ },
    { name: 'inline LaTeX \\(...\\)', re: /\\\([\s\S]+?\\\)/ },
    { name: 'display LaTeX \\[...\\]', re: /\\\[[\s\S]+?\\\]/ },
    { name: 'inline $math$', re: /(?<!\\)\$(?!\s)(?:[^$\n]*[=+\-*/^_\\][^$\n]*)(?<!\s)\$/ },
  ];
  for (const p of latexPatterns) {
    const m = prose.match(p.re);
    if (m) {
      errors.push(`Raw LaTeX detected (${p.name}): "${m[0].slice(0, 80)}"`);
    }
  }

  const anchors = new Set();
  for (const m of md.matchAll(/<a\s+id=["']([^"']+)["']\s*>/g)) {
    anchors.add(m[1]);
  }

  const linkRegex = /!?\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)/g;
  let internalCount = 0;
  let fileCount = 0;
  let svgCount = 0;
  let pngCount = 0;

  for (const m of prose.matchAll(linkRegex)) {
    const rawTarget = m[1];
    if (/^https?:\/\//i.test(rawTarget) || rawTarget.startsWith('mailto:')) {
      continue;
    }
    if (rawTarget.startsWith('#')) {
      internalCount++;
      const slug = rawTarget.slice(1);
      if (!anchors.has(slug)) {
        errors.push(`Broken internal anchor link: ${rawTarget}`);
      }
    } else {
      fileCount++;
      const cleanPath = rawTarget.split('#')[0];
      const abs = resolve(MD_DIR, cleanPath);
      try {
        await access(abs);
        const low = cleanPath.toLowerCase();
        if (low.endsWith('.svg')) svgCount++;
        if (low.endsWith('.png')) pngCount++;
      } catch {
        errors.push(`Broken file link: ${rawTarget} (resolved: ${abs})`);
      }
    }
  }

  console.log(
    `Preflight: ${anchors.size} anchors, ${internalCount} internal links, ${fileCount} file links (${svgCount} SVGs, ${pngCount} PNGs), ${errors.length} error(s).`,
  );
  if (errors.length > 0) {
    throw new Error('Preflight check failed:\n- ' + errors.join('\n- '));
  }
}

async function inlineMediaIntoHtml(html) {
  const imgRegex = /<p>\s*<img\s+src="([^"]+)"\s+alt="([^"]*)"(?:\s+title="([^"]*)")?\s*\/?>\s*<\/p>/gi;
  let out = html;
  let svgInlined = 0;
  let pngInlined = 0;

  const matches = [...html.matchAll(imgRegex)];
  for (const m of matches) {
    const [fullMatch, src, alt] = m;
    if (/^https?:\/\//i.test(src) || src.startsWith('data:')) continue;
    const absPath = resolve(MD_DIR, src);
    const ext = extname(absPath).toLowerCase();

    if (ext === '.svg') {
      let svgText = await readFile(absPath, 'utf8');
      svgText = svgText.replace(/<svg\b([^>]*)>/i, (tag, attrs) => {
        const cleaned = attrs
          .replace(/\bstyle="[^"]*"/i, '')
          .replace(/\bclass="[^"]*"/i, '');
        return `<svg${cleaned} class="diagram-svg" preserveAspectRatio="xMidYMid meet">`;
      });
      const figure = `<figure class="diagram-figure"><div class="diagram-frame">${svgText}</div><figcaption>${alt}</figcaption></figure>`;
      out = out.replace(fullMatch, figure);
      svgInlined++;
    } else if (ext === '.png' || ext === '.jpg' || ext === '.jpeg') {
      const buf = await readFile(absPath);
      const mime = ext === '.png' ? 'image/png' : 'image/jpeg';
      const dataUri = `data:${mime};base64,${buf.toString('base64')}`;
      const figure = `<figure class="diagram-figure"><div class="diagram-frame"><img src="${dataUri}" alt="${alt}" class="diagram-img" /></div><figcaption>${alt}</figcaption></figure>`;
      out = out.replace(fullMatch, figure);
      pngInlined++;
    }
  }

  console.log(`Inlined ${svgInlined} vector SVG(s) and ${pngInlined} PNG image(s).`);
  return { html: out, svgInlined, pngInlined };
}

function enhancePresentationHtml(html) {
  let out = html;

  // Open all <details> elements so Mock answers are always visible in PDF
  out = out.replace(/<details(\s[^>]*)?>/gi, '<details open>');

  // Cover banner for H1 + opening metadata paragraph/blockquote
  out = out.replace(
    /^(<h1>[\s\S]*?<\/h1>\s*<blockquote>[\s\S]*?<\/blockquote>)/,
    '<header class="cover-banner"><div class="cover-kicker">SAGELMS AWS CLOUD PLATFORM · CLOUD &amp; DEVOPS INTERVIEW PLAYBOOK</div>$1</header>',
  );

  // Highlight [ĐIỀN CỦA BẠN] fill-in boxes
  out = out.replace(
    /<li><strong><code>\[ĐIỀN CỦA BẠN\]<\/code>:<\/strong>/g,
    '<li class="fill-in-box"><strong><span class="badge badge-fill">ĐIỀN CỦA BẠN</span></strong>',
  );

  // Evidence badges
  out = out
    .replace(/<code>\[CODE-VERIFIED\]<\/code>/g, '<span class="badge badge-code">CODE-VERIFIED</span>')
    .replace(/<code>\[RUNBOOK-LOGGED\]<\/code>/g, '<span class="badge badge-runbook">RUNBOOK-LOGGED</span>')
    .replace(/<code>\[INFERRED-DESIGN\]<\/code>/g, '<span class="badge badge-inferred">INFERRED-DESIGN</span>')
    .replace(/<code>\[GAP-PRODUCTION\]<\/code>/g, '<span class="badge badge-gap">GAP-PRODUCTION</span>');

  return out;
}

const CSS = `
  @page {
    size: A4;
    margin: 15mm 12.5mm 16mm 12.5mm;
  }
  * { box-sizing: border-box; }
  body {
    font-family: 'Segoe UI', 'Noto Sans', Arial, sans-serif;
    font-size: 11pt;
    line-height: 1.54;
    color: #0f172a;
    margin: 0;
    padding: 0;
    background: #ffffff;
  }
  .cover-banner {
    background: linear-gradient(135deg, #0f172a 0%, #1e3a8a 100%);
    color: #f8fafc;
    border-radius: 10px;
    padding: 18px 20px 14px 20px;
    margin-bottom: 14px;
  }
  .cover-kicker {
    font-size: 8.8pt;
    letter-spacing: 1.4px;
    font-weight: 700;
    color: #93c5fd;
    margin-bottom: 6px;
  }
  .cover-banner h1 {
    font-size: 20.5pt;
    line-height: 1.25;
    color: #ffffff;
    border-bottom: 2px solid rgba(147, 197, 253, 0.45);
    padding-bottom: 8px;
    margin: 0 0 10px 0;
  }
  .cover-banner blockquote {
    background: rgba(255, 255, 255, 0.08);
    border-left: 3px solid #60a5fa;
    color: #e2e8f0;
    margin: 0;
    padding: 8px 12px;
    font-size: 9.8pt;
  }
  .cover-banner code {
    background: rgba(15, 23, 42, 0.55);
    color: #bfdbfe;
  }
  h1 {
    font-size: 20pt;
    line-height: 1.25;
    color: #0f172a;
    border-bottom: 3px solid #1d4ed8;
    padding-bottom: 6px;
    margin-top: 0;
    margin-bottom: 11px;
    page-break-after: avoid;
  }
  h2 {
    font-size: 15pt;
    line-height: 1.3;
    color: #1e3a8a;
    border-bottom: 2px solid #cbd5e1;
    padding-bottom: 4px;
    margin-top: 18px;
    margin-bottom: 9px;
    page-break-after: avoid;
  }
  h3 {
    font-size: 12.5pt;
    line-height: 1.35;
    color: #1d4ed8;
    margin-top: 14px;
    margin-bottom: 6px;
    page-break-after: avoid;
  }
  h4 {
    font-size: 11.2pt;
    color: #334155;
    margin-top: 10px;
    margin-bottom: 4px;
    page-break-after: avoid;
  }
  p { margin: 5px 0 7.5px 0; }
  ul, ol { margin: 4.5px 0 8.5px 0; padding-left: 20px; }
  li { margin: 2.5px 0; }
  a { color: #1d4ed8; text-decoration: none; }
  table {
    border-collapse: collapse;
    width: 100%;
    margin: 9px 0 11px 0;
    font-size: 9.6pt;
    line-height: 1.4;
  }
  thead { display: table-header-group; }
  tr { page-break-inside: avoid; }
  th, td {
    border: 1px solid #cbd5e1;
    padding: 5px 6.5px;
    text-align: left;
    vertical-align: top;
    word-wrap: break-word;
    overflow-wrap: anywhere;
  }
  th {
    background: #eff6ff;
    color: #1e3a8a;
    font-weight: 600;
  }
  tbody tr:nth-child(even) { background: #f8fafc; }
  code {
    font-family: 'Cascadia Code', 'Consolas', 'Courier New', monospace;
    background: #f1f5f9;
    color: #0f172a;
    padding: 1px 4px;
    border-radius: 3px;
    font-size: 9.4pt;
  }
  pre {
    background: #0f172a;
    color: #e2e8f0;
    border-radius: 6px;
    padding: 8px 11px;
    margin: 7px 0 10px 0;
    white-space: pre-wrap;
    word-break: break-word;
    page-break-inside: avoid;
  }
  pre code {
    background: transparent;
    color: #e2e8f0;
    padding: 0;
    font-size: 9pt;
    line-height: 1.44;
  }
  blockquote {
    border-left: 4px solid #2563eb;
    margin: 8px 0 10px 0;
    padding: 7px 11px;
    background: #eff6ff;
    color: #1e293b;
    border-radius: 0 4px 4px 0;
    page-break-inside: avoid;
  }
  details {
    border: 1px solid #cbd5e1;
    border-radius: 6px;
    padding: 7px 11px;
    margin: 7px 0 11px 0;
    background: #f8fafc;
  }
  summary {
    font-weight: 700;
    color: #1e3a8a;
    margin-bottom: 5px;
    cursor: default;
  }
  .badge {
    display: inline-block;
    font-family: 'Segoe UI', Arial, sans-serif;
    font-size: 8.2pt;
    font-weight: 700;
    padding: 1px 6px;
    border-radius: 999px;
    letter-spacing: 0.3px;
    vertical-align: middle;
    margin: 0 2px;
  }
  .badge-code { background: #dcfce7; color: #166534; border: 1px solid #86efac; }
  .badge-runbook { background: #dbeafe; color: #1e40af; border: 1px solid #93c5fd; }
  .badge-inferred { background: #fef3c7; color: #92400e; border: 1px solid #fcd34d; }
  .badge-gap { background: #fee2e2; color: #991b1b; border: 1px solid #fca5a5; }
  .badge-fill { background: #ede9fe; color: #5b21b6; border: 1px solid #c4b5fd; }
  .fill-in-box {
    list-style: none;
    margin: 5px 0 7px -18px;
    padding: 6px 10px;
    background: #f5f3ff;
    border: 1.5px dashed #8b5cf6;
    border-radius: 6px;
    page-break-inside: avoid;
  }
  .diagram-figure {
    margin: 9px 0 13px 0;
    padding: 7px;
    border: 1px solid #cbd5e1;
    border-radius: 8px;
    background: #ffffff;
    page-break-inside: avoid;
    text-align: center;
  }
  .diagram-frame {
    width: 100%;
    overflow: hidden;
  }
  .diagram-svg {
    width: 100% !important;
    height: auto !important;
    max-height: 205mm !important;
    display: block;
    margin: 0 auto;
  }
  .diagram-img {
    max-width: 100%;
    max-height: 190mm;
    height: auto;
    display: block;
    margin: 0 auto;
  }
  .diagram-figure figcaption {
    margin-top: 6px;
    font-size: 9.5pt;
    font-style: italic;
    color: #475569;
  }
`;

async function main() {
  const rawMd = await readFile(MD_PATH, 'utf8');
  await runPreflightChecks(rawMd);

  marked.setOptions({ gfm: true, breaks: false });
  const parsedHtml = marked.parse(rawMd);
  const { html: mediaHtml, svgInlined, pngInlined } = await inlineMediaIntoHtml(parsedHtml);
  const bodyHtml = enhancePresentationHtml(mediaHtml);

  const fullHtml = `<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="utf-8" />
  <title>SageLMS — Cẩm Nang Phỏng Vấn Cloud / DevOps (Fresher–Junior)</title>
  <style>${CSS}</style>
</head>
<body>${bodyHtml}</body>
</html>`;

  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.setContent(fullHtml, { waitUntil: 'networkidle' });

  const brokenDomLinks = await page.evaluate(() => {
    const broken = [];
    document.querySelectorAll('a[href^="#"]').forEach((a) => {
      const id = a.getAttribute('href').slice(1);
      if (id && !document.getElementById(id)) {
        broken.push('#' + id);
      }
    });
    return broken;
  });
  if (brokenDomLinks.length > 0) {
    await browser.close();
    throw new Error(`Broken DOM anchor links: ${brokenDomLinks.join(', ')}`);
  }

  await page.pdf({
    path: PDF_PATH,
    format: 'A4',
    printBackground: true,
    displayHeaderFooter: true,
    outline: true,
    tagged: true,
    margin: { top: '15mm', bottom: '16mm', left: '12.5mm', right: '12.5mm' },
    headerTemplate:
      '<div style="font-size:7.3pt;color:#64748b;width:100%;padding:0 12.5mm;display:flex;justify-content:space-between;font-family:Segoe UI,Arial,sans-serif;"><span>SageLMS — Cẩm Nang Phỏng Vấn Cloud / DevOps (Fresher–Junior)</span><span>AWS Architecture · 8 Triage Cases · 6 STAR · Production Bridge</span></div>',
    footerTemplate:
      '<div style="font-size:7.3pt;color:#64748b;width:100%;padding:0 12.5mm;display:flex;justify-content:space-between;font-family:Segoe UI,Arial,sans-serif;"><span>Xác thực trực tiếp từ mã nguồn, OpenTofu, GitHub Actions &amp; git log</span><span>Trang <span class="pageNumber"></span> / <span class="totalPages"></span></span></div>',
  });

  await browser.close();
  const info = await stat(PDF_PATH);
  console.log(`SUCCESS: PDF generated -> ${PDF_PATH} (${(info.size / 1024).toFixed(1)} KB, ${svgInlined} SVGs, ${pngInlined} PNGs, 0 broken links)`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
