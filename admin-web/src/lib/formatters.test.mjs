import test from 'node:test';
import assert from 'node:assert/strict';

import { peso, manila, day, shortDate, dateRange } from './formatters.js';

test('peso formats PHP currency values with two decimal places max', () => {
  assert.equal(peso.format(0), '₱0.00');
  assert.equal(peso.format(1250), '₱1,250.00');
  assert.equal(peso.format(49.5), '₱49.50');
});

test('manila returns em-dash for empty timestamps and formats valid ISO timestamps', () => {
  assert.equal(manila(null), '—');
  assert.equal(manila(''), '—');
  const formatted = manila('2026-12-23T08:30:00Z');
  assert.match(formatted, /2026/);
  assert.match(formatted, /Dec/);
});

test('day and shortDate handle empty inputs and format Asia/Manila dates', () => {
  assert.equal(day(null), '—');
  assert.equal(day(''), '—');
  assert.equal(shortDate(null), '—');
  assert.equal(shortDate(''), '—');

  assert.match(day('2026-12-23'), /Dec\s+23/);
  assert.match(shortDate('2026-12-23'), /Dec\s+23/);
});

test('dateRange handles missing start, single-day, and multi-day ranges', () => {
  assert.equal(dateRange(null, '2026-12-25'), '—');
  assert.equal(dateRange('2026-12-23', null), day('2026-12-23'));
  assert.equal(dateRange('2026-12-23', '2026-12-23'), day('2026-12-23'));
  assert.equal(
    dateRange('2026-12-23', '2026-12-25'),
    `${day('2026-12-23')} – ${day('2026-12-25')}`,
  );
});
