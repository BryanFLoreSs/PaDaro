// Renders the Privacy Policy and Terms from lib/legal/legal_content.dart into
// the public web pages (landing/<slug>.html) and Markdown review copies
// (docs/legal/<slug>.md), so the app, website, and docs never drift apart.
//
// Run from the mobile/ folder:  dart run tool/generate_legal_pages.dart
import 'dart:io';

import 'package:padaro/legal/legal_content.dart';

void main() {
  final root = Directory.current.parent.path;
  for (final document in legalDocuments) {
    _write('$root/landing/${document.slug}.html', _html(document));
    _write('$root/docs/legal/${document.slug}.md', _markdown(document));
  }
}

void _write(String path, String contents) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(contents);
  stdout.writeln('Wrote $path');
}

const _generatedNote =
    'Generated from mobile/lib/legal/legal_content.dart by '
    'mobile/tool/generate_legal_pages.dart. Edit that file, not this one.';

String _markdown(LegalDocument document) {
  final out = StringBuffer()
    ..writeln('<!-- $_generatedNote -->')
    ..writeln()
    ..writeln('# PaDaro ${document.title}')
    ..writeln()
    ..writeln('**Effective:** $legalEffectiveDate · **Version:** $legalVersion')
    ..writeln();
  for (final section in document.sections) {
    out
      ..writeln('## ${section.heading}')
      ..writeln();
    var inList = false;
    for (final line in section.lines) {
      final bullet = line.startsWith('- ');
      if (inList && !bullet) out.writeln();
      out.writeln(line);
      if (!bullet) out.writeln();
      inList = bullet;
    }
    if (inList) out.writeln();
  }
  return out.toString();
}

String _escape(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _html(LegalDocument document) {
  final body = StringBuffer();
  for (final section in document.sections) {
    body.writeln('      <h2>${_escape(section.heading)}</h2>');
    var inList = false;
    for (final line in section.lines) {
      final bullet = line.startsWith('- ');
      if (bullet && !inList) body.writeln('      <ul>');
      if (!bullet && inList) body.writeln('      </ul>');
      body.writeln(
        bullet
            ? '        <li>${_escape(line.substring(2))}</li>'
            : '      <p>${_escape(line)}</p>',
      );
      inList = bullet;
    }
    if (inList) body.writeln('      </ul>');
  }

  return '''<!doctype html>
<!-- $_generatedNote -->
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${document.title} · PaDaro</title>
  <meta name="description" content="${_escape(document.summary)}">
  <meta name="theme-color" content="#B84111">
  <link rel="icon" href="favicon.ico" sizes="any">
  <link rel="icon" href="assets/favicon.svg" type="image/svg+xml">
  <link rel="icon" href="assets/favicon-32x32.png" type="image/png" sizes="32x32">
  <link rel="apple-touch-icon" sizes="180x180" href="assets/apple-touch-icon-180x180.png">
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&family=Plus+Jakarta+Sans:wght@600;700;800&display=swap" rel="stylesheet">
  <style>
    :root {
      --space-1: 4px;
      --space-2: 8px;
      --space-3: 12px;
      --space-4: 16px;
      --space-5: 24px;
      --space-6: 32px;
      --space-7: 48px;
      --brand: #B84111; --bg: #F6F5F2; --surface: #FFFFFF;
      --ink: #1C1917; --muted: #57534E; --border: #E5E2DC;
      --font-display: "Plus Jakarta Sans", Inter, system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
      --font-body: Inter, system-ui, -apple-system, "Segoe UI", Roboto, Arial, sans-serif;
      color-scheme: light dark;
    }
    @media (prefers-color-scheme: dark) {
      :root { --brand: #F08A4B; --bg: #181615; --surface: #1E1C1A;
        --ink: #F5F5F4; --muted: #A8A29E; --border: #2E2B28; }
    }
    * { box-sizing: border-box; }
    .skip-link { position: absolute; left: -9999px; top: 0; background: var(--surface);
      color: var(--ink); padding: 10px 16px; border-radius: 8px; font-weight: 600;
      border: 2px solid var(--brand); z-index: 100; }
    .skip-link:focus { left: var(--space-4); top: var(--space-4); }
    a:focus-visible, button:focus-visible { outline: 2px solid var(--brand);
      outline-offset: 2px; border-radius: 4px; }
    body { margin: 0; padding: 0 var(--space-4); background: var(--bg); color: var(--ink);
      font: 16px/1.6 var(--font-body); }
    a { color: var(--brand); }
    header, main, footer { max-width: 760px; margin: 0 auto; padding: 0 var(--space-5); }
    header { display: flex; justify-content: space-between; align-items: center;
      gap: var(--space-4); padding-top: var(--space-5); padding-bottom: var(--space-5); }
    header a { display: inline-flex; align-items: center; min-height: 44px; padding: 0 var(--space-1);
      font-family: var(--font-display); font-weight: 700; text-decoration: none; }
    main { background: var(--surface); border: 1px solid var(--border);
      border-radius: 16px; padding: var(--space-5) var(--space-5) var(--space-6); }
    h1, h2 { font-family: var(--font-display); letter-spacing: -0.02em; }
    h1 { margin: 0 0 var(--space-1); font-size: clamp(28px, 5vw, 36px); line-height: 1.15; }
    h2 { margin: var(--space-6) 0 var(--space-2); font-size: 20px; }
    .meta { margin: 0; color: var(--muted); font-size: 14px; }
    ul { padding-left: var(--space-5); }
    li { margin-bottom: var(--space-2); }
    footer { display: flex; flex-wrap: wrap; align-items: center; gap: var(--space-2) var(--space-5); padding-top: var(--space-5);
      padding-bottom: var(--space-6); color: var(--muted); font-size: 14px; }
    footer a { display: inline-flex; align-items: center; min-height: 44px; padding: 0 var(--space-1); }
  </style>
</head>
<body>
  <a class="skip-link" href="#main">Skip to main content</a>
  <header>
    <a href="index.html">← PaDaro</a>
  </header>
  <main id="main">
    <h1>${document.title}</h1>
    <p class="meta">Effective $legalEffectiveDate · Version $legalVersion</p>
${body.toString().trimRight()}
  </main>
  <footer>
    <span>© 2026 PaDaro · Bukidnon, Philippines</span>
    <a href="privacy.html">Privacy Policy</a>
    <a href="terms.html">Terms and Conditions</a>
    <a href="delete-account.html">Delete your account</a>
  </footer>
</body>
</html>
''';
}
