-- Resident On-App Balance top-ups via PayMongo GCash Checkout.
--
-- A resident chooses an amount (₱100–₱50,000) in the app, which calls the
-- create-wallet-topup-checkout Edge Function. Once PayMongo confirms payment
-- via paymongo-webhook (checkout_session.payment.paid), the webhook RPC
-- idempotently marks the top-up paid, credits resident_wallets.balance_php,
-- and appends a 'top_up' row to wallet_transactions.
--
-- Clients never touch wallet_topup_requests directly: reads go through
-- get_my_wallet_topups() and writes go through service_role RPCs.

BEGIN;

-- 1. Allow 'top_up' in wallet_transactions.entry_type.
ALTER TABLE public.wallet_transactions
    DROP CONSTRAINT IF EXISTS wallet_transactions_entry_type_check;
ALTER TABLE public.wallet_transactions
    ADD CONSTRAINT wallet_transactions_entry_type_check
    CHECK (entry_type IN (
        'rental_earning',
        'deposit_refund',
        'booking_payment',
        'adjustment',
        'withdrawal',
        'withdrawal_reversal',
        'top_up'
    ));

-- 2. Wallet top-up requests.
CREATE TABLE IF NOT EXISTS public.wallet_topup_requests (
    topup_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id bigint NOT NULL REFERENCES public.user_accounts (user_id) ON DELETE CASCADE,
    amount_php numeric(12, 2) NOT NULL CHECK (amount_php >= 100 AND amount_php <= 50000),
    status text NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'paid', 'expired', 'cancelled')),
    paymongo_checkout_id text UNIQUE,
    paymongo_checkout_url text,
    paid_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS wallet_topup_requests_user_idx
    ON public.wallet_topup_requests (user_id, created_at DESC);

ALTER TABLE public.wallet_topup_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.wallet_topup_requests FROM PUBLIC, anon, authenticated;

-- 3. Resident: recent top-ups, newest first.
CREATE OR REPLACE FUNCTION public.get_my_wallet_topups(p_limit integer DEFAULT 10)
RETURNS TABLE (
    topup_id bigint,
    amount_php numeric,
    status text,
    paymongo_checkout_url text,
    paid_at timestamptz,
    created_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
    SELECT
        t.topup_id,
        t.amount_php,
        t.status,
        t.paymongo_checkout_url,
        t.paid_at,
        t.created_at
    FROM public.wallet_topup_requests AS t
    WHERE t.user_id = public.my_active_resident_wallet_owner()
    ORDER BY t.created_at DESC
    LIMIT greatest(1, least(coalesce(p_limit, 10), 50))
$$;

REVOKE ALL ON FUNCTION public.get_my_wallet_topups(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_wallet_topups(integer) TO authenticated;

-- 4. Edge Function (service_role): create a pending top-up record before calling PayMongo.
CREATE OR REPLACE FUNCTION public.create_wallet_topup_checkout_record(
    p_user_id bigint,
    p_amount_php numeric
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    v_amount numeric(12, 2) := round(coalesce(p_amount_php, 0), 2);
    v_topup_id bigint;
BEGIN
    IF v_amount < 100 OR v_amount > 50000 THEN
        RAISE EXCEPTION 'Top-up amount must be between ₱100 and ₱50,000.'
            USING ERRCODE = '22023';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.user_accounts AS ua
        WHERE ua.user_id = p_user_id
          AND ua.account_role = 'resident'
          AND ua.account_status = 'active'
    ) THEN
        RAISE EXCEPTION 'Active resident account required.'
            USING ERRCODE = '42501';
    END IF;

    INSERT INTO public.wallet_topup_requests (user_id, amount_php, status)
    VALUES (p_user_id, v_amount, 'pending')
    RETURNING topup_id INTO v_topup_id;

    RETURN v_topup_id;
END;
$$;

-- 5. Edge Function (service_role): attach PayMongo checkout reference.
CREATE OR REPLACE FUNCTION public.finalize_wallet_topup_checkout(
    p_topup_id bigint,
    p_checkout_id text,
    p_checkout_url text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
BEGIN
    UPDATE public.wallet_topup_requests
    SET paymongo_checkout_id = nullif(btrim(coalesce(p_checkout_id, '')), ''),
        paymongo_checkout_url = nullif(btrim(coalesce(p_checkout_url, '')), '')
    WHERE topup_id = p_topup_id
      AND status = 'pending';
END;
$$;

-- 6. Edge Function (service_role): cancel pending top-up if PayMongo session creation fails.
CREATE OR REPLACE FUNCTION public.cancel_wallet_topup_checkout(p_topup_id bigint)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
BEGIN
    UPDATE public.wallet_topup_requests
    SET status = 'cancelled'
    WHERE topup_id = p_topup_id
      AND status = 'pending';
END;
$$;

-- 7. Webhook (service_role): idempotently credit resident_wallets on PayMongo payment.
CREATE OR REPLACE FUNCTION public.record_paymongo_wallet_topup_webhook(
    p_external_event_id text,
    p_event_type text,
    p_topup_id bigint DEFAULT NULL,
    p_checkout_id text DEFAULT NULL,
    p_amount_centavos integer DEFAULT 0
)
RETURNS TABLE (
    duplicate boolean,
    resolved_topup_id bigint,
    credited boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    v_topup_id bigint := CASE WHEN p_topup_id IS NOT NULL AND p_topup_id > 0 THEN p_topup_id ELSE NULL END;
    v_checkout_id text := nullif(btrim(coalesce(p_checkout_id, '')), '');
    topup public.wallet_topup_requests%ROWTYPE;
    v_has_topup boolean := false;
    v_event_id bigint;
    v_amount integer := GREATEST(coalesce(p_amount_centavos, 0), 0);
    v_expected_centavos integer := 0;
    v_event_status text := 'received';
    v_should_credit boolean := false;
BEGIN
    IF v_topup_id IS NULL AND v_checkout_id IS NOT NULL THEN
        SELECT t.topup_id INTO v_topup_id
        FROM public.wallet_topup_requests AS t
        WHERE t.paymongo_checkout_id = v_checkout_id;
    END IF;

    IF v_topup_id IS NOT NULL THEN
        SELECT * INTO topup
        FROM public.wallet_topup_requests AS t
        WHERE t.topup_id = v_topup_id
        FOR UPDATE;
        v_has_topup := FOUND;
        IF NOT v_has_topup THEN
            v_topup_id := NULL;
        END IF;
    END IF;

    IF p_event_type = 'checkout_session.payment.paid' THEN
        IF NOT v_has_topup THEN
            v_event_status := 'unmatched';
        ELSIF topup.paymongo_checkout_id IS NOT NULL
            AND v_checkout_id IS NOT NULL
            AND topup.paymongo_checkout_id <> v_checkout_id THEN
            v_event_status := 'checkout_mismatch';
        ELSIF topup.status <> 'pending' THEN
            v_event_status := 'already_resolved';
        ELSE
            v_expected_centavos := round(topup.amount_php * 100)::integer;
            IF v_expected_centavos > 0 AND v_amount < v_expected_centavos THEN
                v_event_status := 'amount_mismatch';
            ELSE
                v_event_status := 'paid';
                v_should_credit := true;
            END IF;
        END IF;
    END IF;

    INSERT INTO public.payment_events (
        transaction_id,
        provider,
        external_event_id,
        event_type,
        amount_centavos,
        status
    )
    VALUES (
        NULL,
        'paymongo',
        p_external_event_id,
        p_event_type,
        v_amount,
        v_event_status
    )
    ON CONFLICT (external_event_id) DO NOTHING
    RETURNING event_id INTO v_event_id;

    IF v_event_id IS NULL THEN
        RETURN QUERY SELECT true, v_topup_id, false;
        RETURN;
    END IF;

    IF v_should_credit AND v_has_topup THEN
        UPDATE public.wallet_topup_requests
        SET status = 'paid',
            paid_at = coalesce(paid_at, CURRENT_TIMESTAMP)
        WHERE topup_id = topup.topup_id;

        INSERT INTO public.resident_wallets (user_id, balance_php)
        VALUES (topup.user_id, topup.amount_php)
        ON CONFLICT (user_id) DO UPDATE
        SET balance_php = public.resident_wallets.balance_php + EXCLUDED.balance_php,
            updated_at = CURRENT_TIMESTAMP;

        INSERT INTO public.wallet_transactions (
            user_id,
            amount_php,
            entry_type,
            description
        )
        VALUES (
            topup.user_id,
            topup.amount_php,
            'top_up',
            'Wallet top-up via PayMongo GCash'
        );

        RETURN QUERY SELECT false, topup.topup_id, true;
        RETURN;
    END IF;

    RETURN QUERY SELECT false, v_topup_id, false;
END;
$$;

REVOKE ALL ON FUNCTION public.create_wallet_topup_checkout_record(bigint, numeric) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.finalize_wallet_topup_checkout(bigint, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.cancel_wallet_topup_checkout(bigint) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.record_paymongo_wallet_topup_webhook(text, text, bigint, text, integer) FROM PUBLIC, anon, authenticated;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'service_role') THEN
        GRANT EXECUTE ON FUNCTION public.create_wallet_topup_checkout_record(bigint, numeric) TO service_role;
        GRANT EXECUTE ON FUNCTION public.finalize_wallet_topup_checkout(bigint, text, text) TO service_role;
        GRANT EXECUTE ON FUNCTION public.cancel_wallet_topup_checkout(bigint) TO service_role;
        GRANT EXECUTE ON FUNCTION public.record_paymongo_wallet_topup_webhook(text, text, bigint, text, integer) TO service_role;
    END IF;
END;
$$;

COMMIT;
