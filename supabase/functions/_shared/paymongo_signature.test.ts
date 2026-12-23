import { verifyPaymongoSignature, WEBHOOK_TOLERANCE_SECONDS } from './paymongo_signature.ts';

function assertEquals<T>(actual: T, expected: T, msg = ''): void {
  if (actual !== expected) {
    throw new Error(`${msg ? msg + ': ' : ''}expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
  }
}

async function signPayload(timestamp: number, rawBody: string, secret: string): Promise<string> {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const mac = await crypto.subtle.sign('HMAC', key, encoder.encode(`${timestamp}.${rawBody}`));
  return Array.from(new Uint8Array(mac))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

const SECRET = 'whsk_test_secret_123';
const BODY = JSON.stringify({ data: { id: 'evt_1', attributes: { type: 'checkout_session.payment.paid' } } });
const NOW = 1_700_000_000;

Deno.test('verifyPaymongoSignature accepts valid live signature (li=) in both live and test modes', async () => {
  const sig = await signPayload(NOW, BODY, SECRET);
  const header = `t=${NOW},te=,li=${sig}`;
  assertEquals(await verifyPaymongoSignature(BODY, header, SECRET, true, NOW), true);
  assertEquals(await verifyPaymongoSignature(BODY, header, SECRET, false, NOW), true);
});

Deno.test('verifyPaymongoSignature accepts test signature (te=) only when requireLive is false', async () => {
  const sig = await signPayload(NOW, BODY, SECRET);
  const header = `t=${NOW},te=${sig},li=`;
  assertEquals(await verifyPaymongoSignature(BODY, header, SECRET, false, NOW), true);
  assertEquals(await verifyPaymongoSignature(BODY, header, SECRET, true, NOW), false);
});

Deno.test('verifyPaymongoSignature rejects tampered body or wrong secret', async () => {
  const sig = await signPayload(NOW, BODY, SECRET);
  const header = `t=${NOW},te=${sig},li=${sig}`;
  assertEquals(await verifyPaymongoSignature(`${BODY} `, header, SECRET, false, NOW), false);
  assertEquals(await verifyPaymongoSignature(BODY, header, 'wrong_secret', false, NOW), false);
});

Deno.test('verifyPaymongoSignature rejects expired or future timestamps beyond tolerance', async () => {
  const expiredTs = NOW - (WEBHOOK_TOLERANCE_SECONDS + 1);
  const expiredSig = await signPayload(expiredTs, BODY, SECRET);
  assertEquals(
    await verifyPaymongoSignature(BODY, `t=${expiredTs},li=${expiredSig}`, SECRET, true, NOW),
    false,
  );

  const futureTs = NOW + (WEBHOOK_TOLERANCE_SECONDS + 1);
  const futureSig = await signPayload(futureTs, BODY, SECRET);
  assertEquals(
    await verifyPaymongoSignature(BODY, `t=${futureTs},li=${futureSig}`, SECRET, true, NOW),
    false,
  );
});

Deno.test('verifyPaymongoSignature rejects missing or malformed headers', async () => {
  assertEquals(await verifyPaymongoSignature(BODY, '', SECRET, false, NOW), false);
  assertEquals(await verifyPaymongoSignature(BODY, 't=abc,li=deadbeef', SECRET, true, NOW), false);
  assertEquals(await verifyPaymongoSignature(BODY, `t=${NOW}`, SECRET, false, NOW), false);
});
