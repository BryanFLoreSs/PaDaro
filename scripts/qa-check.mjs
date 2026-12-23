#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const failures = [];
const checks = [];

function record(name, ok, detail) {
  checks.push({ name, ok, detail });
  if (!ok) failures.push(`${name}: ${detail}`);
}

// 1. Verify every supabase/tests/*.sql (except bootstrap_postgres.sql) is in verify_postgres.sh.
{
  const testDir = path.join(root, 'supabase', 'tests');
  const verifyScript = fs.readFileSync(path.join(testDir, 'verify_postgres.sh'), 'utf8');
  const sqlFiles = fs
    .readdirSync(testDir)
    .filter((f) => f.endsWith('.sql') && f !== 'bootstrap_postgres.sql')
    .sort();
  const missing = sqlFiles.filter((f) => !verifyScript.includes(`tests/${f}`));
  record(
    'SQL test registry',
    missing.length === 0,
    missing.length === 0
      ? `${sqlFiles.length} SQL test files registered in verify_postgres.sh`
      : `Unregistered SQL tests: ${missing.join(', ')}`,
  );
}

// 2. Verify landing/ HTML pages and local asset references.
{
  const landingDir = path.join(root, 'landing');
  const requiredPages = ['index.html', 'privacy.html', 'terms.html', 'delete-account.html'];
  const missingPages = requiredPages.filter((p) => !fs.existsSync(path.join(landingDir, p)));
  const brokenAssets = [];
  const missingMeta = [];

  for (const page of requiredPages) {
    const filePath = path.join(landingDir, page);
    if (!fs.existsSync(filePath)) continue;
    const html = fs.readFileSync(filePath, 'utf8');
    if (!/<title>[^<]+<\/title>/i.test(html) || !/<meta\s+name=["']viewport["']/i.test(html)) {
      missingMeta.push(page);
    }
    const assetRefs = html.matchAll(/(?:src|href|content)=["'](assets\/[^"'#?]+)["']/gi);
    for (const match of assetRefs) {
      const rel = match[1];
      if (!fs.existsSync(path.join(landingDir, rel))) {
        brokenAssets.push(`${page} -> ${rel}`);
      }
    }
  }

  const ok = missingPages.length === 0 && brokenAssets.length === 0 && missingMeta.length === 0;
  record(
    'Landing pages & assets',
    ok,
    ok
      ? `${requiredPages.length} pages verified with valid metadata and local assets`
      : [
          missingPages.length ? `missing pages: ${missingPages.join(', ')}` : '',
          missingMeta.length ? `missing title/viewport: ${missingMeta.join(', ')}` : '',
          brokenAssets.length ? `broken assets: ${brokenAssets.join(', ')}` : '',
        ]
          .filter(Boolean)
          .join('; '),
  );
}

// 3. Verify .maestro/*.yaml flow hygiene.
{
  const maestroDir = path.join(root, '.maestro');
  const flows = fs.readdirSync(maestroDir).filter((f) => f.endsWith('.yaml')).sort();
  const invalid = [];
  for (const flow of flows) {
    const content = fs.readFileSync(path.join(maestroDir, flow), 'utf8').trim();
    const hasAppId = /^appId:\s*com\.padaro\.app\s*$/m.test(content);
    const hasSeparator = /^---\s*$/m.test(content);
    if (!content || !hasAppId || !hasSeparator) {
      invalid.push(flow);
    }
  }
  record(
    'Maestro flow hygiene',
    flows.length > 0 && invalid.length === 0,
    invalid.length === 0
      ? `${flows.length} Maestro flows valid`
      : `Invalid Maestro flows: ${invalid.join(', ')}`,
  );
}

// 4. Verify .agents/qa-project-context.md contains all 9 required sections.
{
  const contextPath = path.join(root, '.agents', 'qa-project-context.md');
  const requiredSections = [
    'Product',
    'Tech Stack',
    'Test Stack',
    'CI/CD',
    'Environments',
    'Quality Goals',
    'Risk Areas',
    'Team',
    'Conventions',
  ];
  if (!fs.existsSync(contextPath)) {
    record('QA project context', false, '.agents/qa-project-context.md is missing');
  } else {
    const text = fs.readFileSync(contextPath, 'utf8');
    const missingSections = requiredSections.filter(
      (s) => !new RegExp(`^##\\s+${s.replace('/', '\\/')}\\s*$`, 'm').test(text),
    );
    record(
      'QA project context',
      missingSections.length === 0,
      missingSections.length === 0
        ? 'All 9 required sections present'
        : `Missing sections: ${missingSections.join(', ')}`,
    );
  }
}

for (const c of checks) {
  console.log(`${c.ok ? 'PASS' : 'FAIL'} [${c.name}] ${c.detail}`);
}

if (failures.length > 0) {
  console.error(`\nQA check failed (${failures.length} issue${failures.length === 1 ? '' : 's'}).`);
  process.exit(1);
}
