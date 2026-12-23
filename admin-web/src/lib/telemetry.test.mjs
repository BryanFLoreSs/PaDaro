import test from 'node:test';
import assert from 'node:assert/strict';

import { reportWebError, trackWebTiming, runLiveHealthProbes } from './telemetry.js';

test('reportWebError sends truncated error telemetry, throttles duplicates, and never throws', async () => {
  const calls = [];
  const client = {
    rpc: async (fn, payload) => {
      calls.push({ fn, payload });
      return Promise.reject(new Error('telemetry offline'));
    },
  };

  const longMessage = 'x'.repeat(700);
  const err = Object.assign(new Error(longMessage), { code: 'E_TIMEOUT_LONG_' + 'y'.repeat(40) });

  reportWebError(client, 'admin-web', 'load_accounts', err, { page: 1 });
  // Duplicate fingerprint within 60s should be throttled.
  reportWebError(client, 'admin-web', 'load_accounts', err, { page: 2 });

  // Allow fire-and-forget microtask to settle cleanly.
  await new Promise((r) => setTimeout(r, 10));

  assert.equal(calls.length, 1);
  assert.equal(calls[0].fn, 'log_app_telemetry');
  assert.equal(calls[0].payload.p_event_type, 'error');
  assert.equal(calls[0].payload.p_error_message.length, 500);
  assert.equal(calls[0].payload.p_status_code.length, 32);
});

test('trackWebTiming classifies page_load vs api_timing and clamps duration to 0..600000', async () => {
  const calls = [];
  const client = {
    rpc: async (_fn, payload) => {
      calls.push(payload);
      return { error: null };
    },
  };

  trackWebTiming(client, 'admin-web', '/admin/accounts', -50);
  trackWebTiming(client, 'admin-web', 'fetch_ledger', 999_999);
  await new Promise((r) => setTimeout(r, 10));

  assert.equal(calls.length, 2);
  assert.equal(calls[0].p_event_type, 'page_load');
  assert.equal(calls[0].p_duration_ms, 0);
  assert.equal(calls[1].p_event_type, 'api_timing');
  assert.equal(calls[1].p_duration_ms, 600_000);
});

test('runLiveHealthProbes reports healthy and degraded states across all 4 probes', async () => {
  const healthyClient = {
    from: (table) => ({
      select: () => {
        if (table === 'equipment_categories') {
          return Promise.resolve({ error: null });
        }
        return {
          order: () => ({
            limit: () => Promise.resolve({ data: [], error: null }),
          }),
        };
      },
    }),
    auth: {
      getSession: async () => ({ data: { session: { user: { id: 'u1' } } }, error: null }),
    },
    storage: {
      from: () => ({
        list: async () => ({ error: null }),
      }),
    },
  };

  const healthy = await runLiveHealthProbes(healthyClient);
  assert.equal(healthy.length, 4);
  assert.ok(healthy.every((p) => p.status === 'healthy'));
  assert.equal(healthy[1].detail, 'Session verified');
  assert.equal(healthy[3].detail, 'No webhook events yet');

  const degradedClient = {
    from: (table) => ({
      select: () => {
        if (table === 'equipment_categories') {
          return Promise.resolve({ error: new Error('db down') });
        }
        return {
          order: () => ({
            limit: () => Promise.resolve({ data: [{ status: 'paid' }], error: null }),
          }),
        };
      },
    }),
    auth: {
      getSession: async () => ({ data: { session: null }, error: null }),
    },
    storage: {
      from: () => ({
        list: async () => ({ error: new Error('bucket denied') }),
      }),
    },
  };

  const mixed = await runLiveHealthProbes(degradedClient);
  assert.equal(mixed[0].status, 'degraded');
  assert.equal(mixed[0].detail, 'db down');
  assert.equal(mixed[1].status, 'healthy');
  assert.equal(mixed[1].detail, 'No active session');
  assert.equal(mixed[2].status, 'degraded');
  assert.equal(mixed[3].status, 'healthy');
  assert.equal(mixed[3].detail, 'Latest: paid');
});
