export const WEBHOOK_TOLERANCE_SECONDS = 300;

/**
 * Verifies a PayMongo `Paymongo-Signature` HMAC-SHA256 header against the raw request body.
 */
export async function verifyPaymongoSignature(
  rawBody: string,
  header: string,
  secret: string,
  requireLive: boolean,
  nowSeconds: number = Math.floor(Date.now() / 1000),
): Promise<boolean> {
  const parts = Object.fromEntries(
    header.split(',').map((part) => {
      const [k, ...v] = part.trim().split('=');
      return [k, v.join('=')];
    }),
  );
  const timestamp = parts.t;
  const expected = requireLive ? parts.li : (parts.li || parts.te);
  if (!timestamp || !expected) return false;

  const tsSeconds = Number(timestamp);
  if (!Number.isInteger(tsSeconds) || tsSeconds <= 0) return false;
  if (Math.abs(nowSeconds - tsSeconds) > WEBHOOK_TOLERANCE_SECONDS) return false;

  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const mac = await crypto.subtle.sign('HMAC', key, encoder.encode(`${timestamp}.${rawBody}`));
  const computed = Array.from(new Uint8Array(mac))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');

  if (computed.length !== expected.length) return false;
  let diff = 0;
  for (let i = 0; i < computed.length; i++) {
    diff |= computed.charCodeAt(i) ^ expected.charCodeAt(i);
  }
  return diff === 0;
}
