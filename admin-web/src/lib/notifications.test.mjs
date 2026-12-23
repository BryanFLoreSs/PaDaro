import test from 'node:test';
import assert from 'node:assert/strict';

import {
  NOTIFICATION_CATEGORY_META,
  NOTIFICATION_TEMPLATES,
  fetchMyNotifications,
  markNotificationRead,
  sendNotificationEmail,
} from './notifications.js';

test('NOTIFICATION_TEMPLATES entries are well-formed and map to known categories', () => {
  assert.ok(NOTIFICATION_TEMPLATES.length > 0);
  const seenIds = new Set();
  for (const tpl of NOTIFICATION_TEMPLATES) {
    assert.ok(tpl.id && !seenIds.has(tpl.id), `unique id for ${tpl.id}`);
    seenIds.add(tpl.id);
    assert.ok(tpl.label?.trim());
    assert.ok(tpl.audience?.trim());
    assert.ok(tpl.title?.trim());
    assert.ok(tpl.body?.trim());
    assert.ok(
      Object.hasOwn(NOTIFICATION_CATEGORY_META, tpl.category),
      `unknown category ${tpl.category} on ${tpl.id}`,
    );
  }
});

test('fetchMyNotifications passes limit_count, defaults null data to [], and propagates errors', async () => {
  const calls = [];
  const okClient = {
    rpc: async (fn, params) => {
      calls.push({ fn, params });
      return { data: null, error: null };
    },
  };

  assert.deepEqual(await fetchMyNotifications(okClient), []);
  assert.deepEqual(calls[0], { fn: 'get_my_notifications', params: { limit_count: 30 } });

  await fetchMyNotifications(okClient, 10);
  assert.deepEqual(calls[1], { fn: 'get_my_notifications', params: { limit_count: 10 } });

  const errClient = {
    rpc: async () => ({ data: null, error: new Error('rpc failed') }),
  };
  await assert.rejects(() => fetchMyNotifications(errClient), /rpc failed/);
});

test('markNotificationRead forwards target_notification_id and propagates errors', async () => {
  const calls = [];
  const okClient = {
    rpc: async (fn, params) => {
      calls.push({ fn, params });
      return { error: null };
    },
  };

  await markNotificationRead(okClient);
  await markNotificationRead(okClient, 42);
  assert.deepEqual(calls, [
    { fn: 'mark_notification_read', params: { target_notification_id: null } },
    { fn: 'mark_notification_read', params: { target_notification_id: 42 } },
  ]);

  const errClient = {
    rpc: async () => ({ error: new Error('mark failed') }),
  };
  await assert.rejects(() => markNotificationRead(errClient, 42), /mark failed/);
});

test('sendNotificationEmail invokes edge function and handles invoke or payload errors', async () => {
  const okClient = {
    functions: {
      invoke: async (name, opts) => {
        assert.equal(name, 'send-notification-email');
        assert.deepEqual(opts.body, { subject: 'Hi' });
        return { data: { sent: true }, error: null };
      },
    },
  };
  assert.deepEqual(await sendNotificationEmail(okClient, { subject: 'Hi' }), { sent: true });

  const invokeErrClient = {
    functions: {
      invoke: async () => ({ data: null, error: new Error('network down') }),
    },
  };
  await assert.rejects(() => sendNotificationEmail(invokeErrClient, {}), /network down/);

  const payloadErrClient = {
    functions: {
      invoke: async () => ({ data: { error: 'bad recipient' }, error: null }),
    },
  };
  await assert.rejects(() => sendNotificationEmail(payloadErrClient, {}), /bad recipient/);
});
