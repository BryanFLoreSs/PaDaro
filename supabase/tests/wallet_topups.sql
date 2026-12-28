-- Verifies 20261226010000_wallet_topups.sql.
-- Runs inside BEGIN ... ROLLBACK so nothing is persisted.

BEGIN;

DO $$
DECLARE
    v_res_auth uuid := gen_random_uuid();
    v_other_auth uuid := gen_random_uuid();
    v_res_id bigint;
    v_other_id bigint;
    v_topup_id bigint;
    v_bad_topup_id bigint;
    v_balance numeric;
    v_count bigint;
    v_dup boolean;
    v_resolved bigint;
    v_credited boolean;
    v_status text;
BEGIN
    INSERT INTO auth.users (id, email, email_confirmed_at) VALUES
        (v_res_auth, 'topup_res@padaro.local', now()),
        (v_other_auth, 'topup_other@padaro.local', now());

    INSERT INTO public.user_accounts (auth_user_id, full_name, email, account_role, account_status, verification_status)
    VALUES (v_res_auth, 'TopUp Resident', 'topup_res@padaro.local', 'resident', 'active', 'verified')
    RETURNING user_id INTO v_res_id;

    INSERT INTO public.user_accounts (auth_user_id, full_name, email, account_role, account_status, verification_status)
    VALUES (v_other_auth, 'TopUp Other', 'topup_other@padaro.local', 'resident', 'active', 'verified')
    RETURNING user_id INTO v_other_id;

    -- 1. Range validation (< 100 and > 50,000 rejected).
    BEGIN
        PERFORM public.create_wallet_topup_checkout_record(v_res_id, 50);
        RAISE EXCEPTION 'Below-minimum top-up accepted';
    EXCEPTION WHEN SQLSTATE '22023' THEN NULL;
    END;

    BEGIN
        PERFORM public.create_wallet_topup_checkout_record(v_res_id, 50001);
        RAISE EXCEPTION 'Above-maximum top-up accepted';
    EXCEPTION WHEN SQLSTATE '22023' THEN NULL;
    END;

    -- 2. Create & finalize top-up checkout record.
    v_topup_id := public.create_wallet_topup_checkout_record(v_res_id, 500);
    PERFORM public.finalize_wallet_topup_checkout(
        v_topup_id,
        'cs_test_topup_500',
        'https://checkout.paymongo.com/cs_test_topup_500'
    );

    -- 3. Amount mismatch does not credit balance.
    v_bad_topup_id := public.create_wallet_topup_checkout_record(v_res_id, 1000);
    PERFORM public.finalize_wallet_topup_checkout(
        v_bad_topup_id,
        'cs_test_topup_1000',
        'https://checkout.paymongo.com/cs_test_topup_1000'
    );
    SELECT duplicate, resolved_topup_id, credited
    INTO v_dup, v_resolved, v_credited
    FROM public.record_paymongo_wallet_topup_webhook(
        'evt_topup_mismatch',
        'checkout_session.payment.paid',
        v_bad_topup_id,
        'cs_test_topup_1000',
        50000
    );
    IF v_dup OR v_credited THEN
        RAISE EXCEPTION 'Expected mismatch webhook not to credit (dup=%, credited=%)', v_dup, v_credited;
    END IF;

    -- 4. Valid webhook credits balance + appends wallet_transactions.
    SELECT duplicate, resolved_topup_id, credited
    INTO v_dup, v_resolved, v_credited
    FROM public.record_paymongo_wallet_topup_webhook(
        'evt_topup_paid_1',
        'checkout_session.payment.paid',
        v_topup_id,
        'cs_test_topup_500',
        50000
    );
    IF v_dup OR NOT v_credited OR v_resolved <> v_topup_id THEN
        RAISE EXCEPTION 'Expected top-up webhook to credit (dup=%, resolved=%, credited=%)', v_dup, v_resolved, v_credited;
    END IF;

    -- 5. Duplicate webhook event is idempotent (balance not double-credited).
    SELECT duplicate, resolved_topup_id, credited
    INTO v_dup, v_resolved, v_credited
    FROM public.record_paymongo_wallet_topup_webhook(
        'evt_topup_paid_1',
        'checkout_session.payment.paid',
        v_topup_id,
        'cs_test_topup_500',
        50000
    );
    IF NOT v_dup OR v_credited THEN
        RAISE EXCEPTION 'Duplicate webhook event was not ignored';
    END IF;

    SELECT balance_php INTO v_balance
    FROM public.resident_wallets
    WHERE user_id = v_res_id;
    IF v_balance <> 500 THEN
        RAISE EXCEPTION 'Expected balance 500 after top-up, got %', v_balance;
    END IF;

    SELECT count(*) INTO v_count
    FROM public.wallet_transactions
    WHERE user_id = v_res_id AND entry_type = 'top_up';
    IF v_count <> 1 THEN
        RAISE EXCEPTION 'Expected 1 top_up ledger entry, got %', v_count;
    END IF;

    -- 6. Authenticated resident can read own top-ups via RPC, not direct table.
    PERFORM set_config('request.jwt.claim.sub', v_res_auth::text, true);
    EXECUTE 'SET LOCAL ROLE authenticated';

    SELECT status INTO v_status
    FROM public.get_my_wallet_topups(5)
    WHERE topup_id = v_topup_id;
    IF v_status <> 'paid' THEN
        RAISE EXCEPTION 'Expected paid status in get_my_wallet_topups, got %', v_status;
    END IF;

    BEGIN
        PERFORM count(*) FROM public.wallet_topup_requests;
        RAISE EXCEPTION 'Direct SELECT on wallet_topup_requests was allowed for authenticated';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;

    -- 7. Other resident sees 0 of first resident's top-ups.
    PERFORM set_config('request.jwt.claim.sub', v_other_auth::text, true);
    SELECT count(*) INTO v_count FROM public.get_my_wallet_topups(5);
    IF v_count <> 0 THEN
        RAISE EXCEPTION 'Other resident saw % top-ups', v_count;
    END IF;

    -- 8. Cancel, checkout_mismatch, and already_resolved webhook handling.
    EXECUTE 'RESET ROLE';

    -- Cancel pending top-up.
    v_bad_topup_id := public.create_wallet_topup_checkout_record(v_res_id, 250);
    PERFORM public.cancel_wallet_topup_checkout(v_bad_topup_id);
    SELECT status INTO v_status FROM public.wallet_topup_requests WHERE topup_id = v_bad_topup_id;
    IF v_status <> 'cancelled' THEN
        RAISE EXCEPTION 'Expected cancelled status, got %', v_status;
    END IF;

    -- Checkout mismatch does not credit balance.
    v_bad_topup_id := public.create_wallet_topup_checkout_record(v_res_id, 300);
    PERFORM public.finalize_wallet_topup_checkout(
        v_bad_topup_id,
        'cs_test_expected_300',
        'https://checkout.paymongo.com/cs_test_expected_300'
    );
    SELECT duplicate, resolved_topup_id, credited
    INTO v_dup, v_resolved, v_credited
    FROM public.record_paymongo_wallet_topup_webhook(
        'evt_topup_checkout_mismatch',
        'checkout_session.payment.paid',
        v_bad_topup_id,
        'cs_test_wrong_checkout',
        30000
    );
    IF v_dup OR v_credited THEN
        RAISE EXCEPTION 'Expected checkout_mismatch not to credit (dup=%, credited=%)', v_dup, v_credited;
    END IF;

    -- Already resolved top-up does not credit again on a distinct event ID.
    SELECT duplicate, resolved_topup_id, credited
    INTO v_dup, v_resolved, v_credited
    FROM public.record_paymongo_wallet_topup_webhook(
        'evt_topup_already_resolved',
        'checkout_session.payment.paid',
        v_topup_id,
        'cs_test_topup_500',
        50000
    );
    IF v_dup OR v_credited THEN
        RAISE EXCEPTION 'Expected already_resolved not to credit (dup=%, credited=%)', v_dup, v_credited;
    END IF;
END;
$$;

ROLLBACK;
