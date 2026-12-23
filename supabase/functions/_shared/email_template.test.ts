import { buildBrandedHtml, escapeHtml, isReservedTestAddress } from './email_template.ts';

function assertEquals<T>(actual: T, expected: T, msg = ''): void {
  if (actual !== expected) {
    throw new Error(`${msg ? msg + ': ' : ''}expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
  }
}

function assertIncludes(haystack: string, needle: string, msg = ''): void {
  if (!haystack.includes(needle)) {
    throw new Error(`${msg ? msg + ': ' : ''}expected output to include ${JSON.stringify(needle)}`);
  }
}

function assertNotIncludes(haystack: string, needle: string, msg = ''): void {
  if (haystack.includes(needle)) {
    throw new Error(`${msg ? msg + ': ' : ''}expected output NOT to include ${JSON.stringify(needle)}`);
  }
}

Deno.test('escapeHtml escapes HTML special characters', () => {
  assertEquals(
    escapeHtml(`<script>alert("x" & 'y')</script>`),
    '&lt;script&gt;alert(&quot;x&quot; &amp; &#39;y&#39;)&lt;/script&gt;',
  );
});

Deno.test('isReservedTestAddress rejects reserved domains/TLDs and allows real domains', () => {
  assertEquals(isReservedTestAddress('user@example.com'), true);
  assertEquals(isReservedTestAddress('user@sub.example.org'), true);
  assertEquals(isReservedTestAddress('dev@padaro.test'), true);
  assertEquals(isReservedTestAddress('admin@local.localhost'), true);
  assertEquals(isReservedTestAddress(''), true);
  assertEquals(isReservedTestAddress('bryan@padaro.ph'), false);
  assertEquals(isReservedTestAddress('owner@gmail.com'), false);
});

Deno.test('buildBrandedHtml escapes untrusted inputs, formats line breaks, and maps categories', () => {
  const html = buildBrandedHtml(
    '<b>Approved</b>',
    'Line 1\n<script>bad()</script>',
    '<img src=x>',
    'id_verification',
  );

  assertIncludes(html, 'ID Verification');
  assertIncludes(html, '&lt;b&gt;Approved&lt;/b&gt;');
  assertIncludes(html, 'Line 1<br />&lt;script&gt;bad()&lt;/script&gt;');
  assertIncludes(html, '&lt;img src=x&gt;');
  assertNotIncludes(html, '<script>bad()</script>');

  const fallbackHtml = buildBrandedHtml('Notice', 'Body', '', 'overdue_alert');
  assertIncludes(fallbackHtml, 'PaDaro Member');
});
