// Handles PayMongo webhook events (checkout_session.payment.paid) idempotently.
// Secrets required:
//   supabase secrets set PAYMONGO_WEBHOOK_SECRET=whsk_... SUPABASE_URL=... SUPABASE_SERVICE_ROLE_KEY=...

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1';
import { verifyPaymongoSignature } from '../_shared/paymongo_signature.ts';

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response('Method not allowed', { status: 405 });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const webhookSecret = Deno.env.get('PAYMONGO_WEBHOOK_SECRET');
  if (!supabaseUrl || !serviceKey || !webhookSecret) {
    return new Response('Webhook not configured', { status: 500 });
  }

  const requireLive = Deno.env.get('PAYMONGO_LIVE_MODE') === 'true';
  const rawBody = await req.text();
  const sigHeader = req.headers.get('Paymongo-Signature') || '';
  const valid = await verifyPaymongoSignature(rawBody, sigHeader, webhookSecret, requireLive);
  if (!valid) {
    return new Response('Invalid signature', { status: 401 });
  }

  let payload: Record<string, any>;
  try {
    payload = JSON.parse(rawBody);
  } catch {
    return new Response('Invalid JSON body', { status: 400 });
  }
  const eventId = payload?.data?.id as string | undefined;
  const eventType = payload?.data?.attributes?.type as string | undefined;
  const resource = payload?.data?.attributes?.data;
  const checkoutId = resource?.id as string | undefined;
  const metadata = resource?.attributes?.metadata || {};
  const txId = Number(metadata.transaction_id);
  const topupId = Number(metadata.topup_id);
  let isWalletTopUp =
    metadata.kind === 'wallet_topup' ||
    (Number.isInteger(topupId) && topupId > 0);

  if (!eventId || !eventType) {
    return new Response('Malformed event', { status: 400 });
  }

  const admin = createClient(supabaseUrl, serviceKey);

  if (!isWalletTopUp && !(Number.isInteger(txId) && txId > 0) && checkoutId) {
    const { data: matchedTopup } = await admin
      .from('wallet_topup_requests')
      .select('topup_id')
      .eq('paymongo_checkout_id', checkoutId)
      .maybeSingle();
    if (matchedTopup) {
      isWalletTopUp = true;
    }
  }

  const payments = Array.isArray(resource?.attributes?.payments) ? resource.attributes.payments : [];
  const amountCentavos = payments.reduce(
    (sum: number, p: Record<string, any>) => sum + Number(p?.attributes?.amount || 0),
    0,
  );
  const roundedCentavos = Number.isFinite(amountCentavos) && amountCentavos >= 0 ? Math.round(amountCentavos) : 0;

  const { data: webhookRows, error: webhookError } = isWalletTopUp
    ? await admin.rpc('record_paymongo_wallet_topup_webhook', {
        p_external_event_id: eventId,
        p_event_type: eventType,
        p_topup_id: Number.isInteger(topupId) && topupId > 0 ? topupId : null,
        p_checkout_id: checkoutId ?? null,
        p_amount_centavos: roundedCentavos,
      })
    : await admin.rpc('record_paymongo_payment_webhook', {
        p_external_event_id: eventId,
        p_event_type: eventType,
        p_transaction_id: Number.isInteger(txId) && txId > 0 ? txId : null,
        p_checkout_id: checkoutId ?? null,
        p_amount_centavos: roundedCentavos,
      });

  if (webhookError) {
    return new Response('Failed to process payment webhook', { status: 500 });
  }

  const result = Array.isArray(webhookRows) ? webhookRows[0] : webhookRows;
  if (result?.duplicate) {
    return new Response(JSON.stringify({ ok: true, duplicate: true }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  return new Response(JSON.stringify({ ok: true }), {
    status: 200,
    headers: { 'Content-Type': 'application/json' },
  });
});
