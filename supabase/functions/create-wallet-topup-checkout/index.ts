// Creates a PayMongo GCash Checkout Session for a resident On-App Balance top-up.
// Secrets required:
//   supabase secrets set PAYMONGO_SECRET_KEY=sk_test_... SUPABASE_URL=... SUPABASE_SERVICE_ROLE_KEY=...
// Optional:
//   supabase secrets set PAYMONGO_SUCCESS_URL=https://padaro.vercel.app/?payment=success
//   supabase secrets set PAYMONGO_CANCEL_URL=https://padaro.vercel.app/?payment=cancelled

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

const MIN_TOPUP_PHP = 100;
const MAX_TOPUP_PHP = 50000;

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return json(405, { error: 'Method not allowed' });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const paymongoKey = Deno.env.get('PAYMONGO_SECRET_KEY');
  if (!supabaseUrl || !serviceKey || !paymongoKey) {
    return json(500, { error: 'PayMongo payment service is not configured yet.' });
  }

  const authHeader = req.headers.get('Authorization') || '';
  const token = authHeader.replace(/^Bearer\s+/i, '').trim();
  if (!token) {
    return json(401, { error: 'Sign in required' });
  }

  let body: { amount_php?: number };
  try {
    const parsed = await req.json();
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
      return json(400, { error: 'Invalid JSON request body' });
    }
    body = parsed;
  } catch {
    return json(400, { error: 'Invalid JSON request body' });
  }

  const rawAmount = Number(body.amount_php);
  if (!Number.isFinite(rawAmount)) {
    return json(400, { error: 'Valid amount_php is required' });
  }
  const amountPhp = Math.round(rawAmount * 100) / 100;
  if (amountPhp < MIN_TOPUP_PHP || amountPhp > MAX_TOPUP_PHP) {
    return json(400, { error: `Top-up amount must be between ₱${MIN_TOPUP_PHP} and ₱${MAX_TOPUP_PHP.toLocaleString()}.` });
  }

  const admin = createClient(supabaseUrl, serviceKey);
  const { data: userData, error: authError } = await admin.auth.getUser(token);
  if (authError || !userData?.user) {
    return json(401, { error: 'Invalid session' });
  }

  const { data: account } = await admin
    .from('user_accounts')
    .select('user_id, full_name, email')
    .eq('auth_user_id', userData.user.id)
    .eq('account_role', 'resident')
    .eq('account_status', 'active')
    .maybeSingle();

  if (!account) {
    return json(403, { error: 'Active PaDaro account required' });
  }

  const { data: topupIdData, error: createError } = await admin.rpc('create_wallet_topup_checkout_record', {
    p_user_id: account.user_id,
    p_amount_php: amountPhp,
  });

  const topupId = Number(topupIdData);
  if (createError || !Number.isInteger(topupId) || topupId <= 0) {
    return json(500, { error: 'Failed to create wallet top-up record' });
  }

  const amountCentavos = Math.round(amountPhp * 100);
  const successUrl =
    Deno.env.get('PAYMONGO_SUCCESS_URL') || `${supabaseUrl}/functions/v1/paymongo-return?status=success`;
  const cancelUrl =
    Deno.env.get('PAYMONGO_CANCEL_URL') || `${supabaseUrl}/functions/v1/paymongo-return?status=cancel`;

  const encodedAuth = btoa(`${paymongoKey}:`);
  let paymongoRes: Response;
  try {
    paymongoRes = await fetch('https://api.paymongo.com/v1/checkout_sessions', {
      method: 'POST',
      headers: {
        Authorization: `Basic ${encodedAuth}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        data: {
          attributes: {
            billing: {
              name: account.full_name,
              email: account.email,
            },
            send_email_receipt: true,
            show_description: true,
            show_line_items: true,
            description: `PaDaro Wallet Top-Up #${topupId}`,
            line_items: [
              {
                currency: 'PHP',
                amount: amountCentavos,
                name: `PaDaro On-App Balance Top-Up (#${topupId})`,
                quantity: 1,
              },
            ],
            payment_method_types: ['gcash'],
            reference_number: `PaDaro-TOPUP-${topupId}`,
            success_url: successUrl,
            cancel_url: cancelUrl,
            metadata: {
              kind: 'wallet_topup',
              topup_id: String(topupId),
              user_id: String(account.user_id),
            },
          },
        },
      }),
    });
  } catch {
    await admin.rpc('cancel_wallet_topup_checkout', { p_topup_id: topupId });
    return json(502, { error: 'PayMongo checkout creation failed' });
  }

  if (!paymongoRes.ok) {
    const detail = await paymongoRes.text();
    console.error(`PayMongo wallet top-up failed (${paymongoRes.status}): ${detail.slice(0, 500)}`);
    await admin.rpc('cancel_wallet_topup_checkout', { p_topup_id: topupId });
    return json(502, { error: 'PayMongo checkout creation failed. Please try again.' });
  }

  const paymongoJson = await paymongoRes.json();
  const checkoutId = paymongoJson?.data?.id as string | undefined;
  const checkoutUrl = paymongoJson?.data?.attributes?.checkout_url as string | undefined;
  if (!checkoutId || !checkoutUrl) {
    await admin.rpc('cancel_wallet_topup_checkout', { p_topup_id: topupId });
    return json(502, { error: 'PayMongo returned an incomplete checkout session' });
  }

  const { error: updateError } = await admin.rpc('finalize_wallet_topup_checkout', {
    p_topup_id: topupId,
    p_checkout_id: checkoutId,
    p_checkout_url: checkoutUrl,
  });

  if (updateError) {
    await admin.rpc('cancel_wallet_topup_checkout', { p_topup_id: topupId });
    return json(500, { error: 'Failed to save checkout session reference' });
  }

  return json(200, {
    topup_id: topupId,
    checkout_id: checkoutId,
    checkout_url: checkoutUrl,
    amount_php: amountPhp,
  });
});
