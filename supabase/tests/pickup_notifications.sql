-- Verifies pickup-due notifications, idempotency via pickup_reminder_stage,
-- same-day payment pickup_action notifications, and get_my_pickup_due_bookings().
BEGIN;

INSERT INTO auth.users (id, email, email_confirmed_at, raw_user_meta_data) VALUES
('92000000-0000-4000-8000-000000000001', 'pickup-owner@example.invalid', now(), '{"full_name": "Pickup Owner"}'::jsonb),
('92000000-0000-4000-8000-000000000002', 'pickup-renter@example.invalid', now(), '{"full_name": "Pickup Renter"}'::jsonb),
('92000000-0000-4000-8000-000000000003', 'pickup-admin@example.invalid', now(), '{"full_name": "Pickup Admin"}'::jsonb);

INSERT INTO public.user_accounts (auth_user_id, full_name, email, account_role, account_status, verification_status) VALUES
('92000000-0000-4000-8000-000000000001', 'Pickup Owner', 'pickup-owner@example.invalid', 'resident', 'active', 'verified'),
('92000000-0000-4000-8000-000000000002', 'Pickup Renter', 'pickup-renter@example.invalid', 'resident', 'active', 'verified'),
('92000000-0000-4000-8000-000000000003', 'Pickup Admin', 'pickup-admin@example.invalid', 'administrator', 'active', 'verified');

-- Create and approve a listing as owner.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '92000000-0000-4000-8000-000000000001', true);
SELECT set_config('padaro.test_pickup_listing',
    public.create_equipment_listing('Pickup Rototiller', 'Rototiller ready for pickup tests', 'rent', 250)::text,
    true);

RESET ROLE;
INSERT INTO public.listing_reviews (listing_id, administrator_id, review_outcome)
SELECT
    current_setting('padaro.test_pickup_listing')::bigint,
    (SELECT user_id FROM public.user_accounts WHERE account_role = 'administrator' ORDER BY user_id DESC LIMIT 1),
    'approved'
WHERE NOT EXISTS (
    SELECT 1 FROM public.listing_reviews WHERE listing_id = current_setting('padaro.test_pickup_listing')::bigint
);

-- Case A: Unpaid booking starting today -> notify_pickup_due_bookings() notifies renter once.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '92000000-0000-4000-8000-000000000002', true);
SELECT set_config('padaro.test_pickup_req_a',
    public.request_equipment_listing(
        current_setting('padaro.test_pickup_listing')::bigint,
        (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date,
        ((CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date + 1),
        'rent'
    )::text,
    true);

SELECT set_config('request.jwt.claim.sub', '92000000-0000-4000-8000-000000000001', true);
SELECT public.advance_equipment_request(current_setting('padaro.test_pickup_req_a')::bigint, 'approve');

RESET ROLE;
DO $$
DECLARE
    first_count integer;
    second_count integer;
    stage text;
BEGIN
    first_count := public.notify_pickup_due_bookings();
    IF first_count <> 1 THEN
        RAISE EXCEPTION 'Expected 1 unpaid pickup booking notified, got %', first_count;
    END IF;

    second_count := public.notify_pickup_due_bookings();
    IF second_count <> 0 THEN
        RAISE EXCEPTION 'Expected 0 on second run (idempotent unpaid), got %', second_count;
    END IF;

    SELECT pickup_reminder_stage INTO stage
    FROM public.equipment_transactions
    WHERE request_id = current_setting('padaro.test_pickup_req_a')::bigint;
    IF stage <> 'unpaid' THEN
        RAISE EXCEPTION 'Expected pickup_reminder_stage = unpaid, got %', stage;
    END IF;
END;
$$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '92000000-0000-4000-8000-000000000002', true);
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.get_my_notifications(20)
        WHERE action_type = 'pickup_action'
          AND email_status = 'queued'
          AND title LIKE 'Pickup today — deposit needed:%'
          AND action_payload->>'role' = 'renter'
    ) THEN
        RAISE EXCEPTION 'Renter did not receive unpaid pickup_action notification';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.get_my_pickup_due_bookings()
        WHERE request_id = current_setting('padaro.test_pickup_req_a')::bigint
          AND is_owner = false
    ) THEN
        RAISE EXCEPTION 'get_my_pickup_due_bookings missing unpaid booking for renter';
    END IF;
END;
$$;

-- Case B: Same-day payment -> trigger sends pickup_action to both owner & renter and sets stage = ready.
RESET ROLE;
UPDATE public.equipment_transactions
SET payment_status = 'paid',
    deposit_confirmed_at = CURRENT_TIMESTAMP
WHERE request_id = current_setting('padaro.test_pickup_req_a')::bigint;

DO $$
DECLARE
    stage text;
    followup_count integer;
BEGIN
    SELECT pickup_reminder_stage INTO stage
    FROM public.equipment_transactions
    WHERE request_id = current_setting('padaro.test_pickup_req_a')::bigint;
    IF stage <> 'ready' THEN
        RAISE EXCEPTION 'Expected pickup_reminder_stage = ready after same-day payment, got %', stage;
    END IF;

    followup_count := public.notify_pickup_due_bookings();
    IF followup_count <> 0 THEN
        RAISE EXCEPTION 'Expected 0 after same-day payment already notified, got %', followup_count;
    END IF;
END;
$$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '92000000-0000-4000-8000-000000000001', true);
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.get_my_notifications(20)
        WHERE category = 'payment'
          AND action_type = 'pickup_action'
          AND action_payload->>'role' = 'owner'
          AND (action_payload->>'request_id')::bigint = current_setting('padaro.test_pickup_req_a')::bigint
    ) THEN
        RAISE EXCEPTION 'Owner did not receive same-day payment pickup_action notification';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.get_my_pickup_due_bookings()
        WHERE request_id = current_setting('padaro.test_pickup_req_a')::bigint
          AND is_owner = true
    ) THEN
        RAISE EXCEPTION 'get_my_pickup_due_bookings missing ready booking for owner';
    END IF;
END;
$$;

-- Release Case A and confirm get_my_pickup_due_bookings() no longer returns it.
SELECT public.advance_equipment_request(current_setting('padaro.test_pickup_req_a')::bigint, 'release');
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM public.get_my_pickup_due_bookings()
        WHERE request_id = current_setting('padaro.test_pickup_req_a')::bigint
    ) THEN
        RAISE EXCEPTION 'Released booking should not appear in get_my_pickup_due_bookings';
    END IF;
END;
$$;

-- Case C: Pre-paid booking arriving on pickup day -> notify_pickup_due_bookings notifies both parties once.
SELECT set_config('request.jwt.claim.sub', '92000000-0000-4000-8000-000000000001', true);
SELECT set_config('padaro.test_pickup_listing_c',
    public.create_equipment_listing('Pickup Rototiller', 'Second rototiller for Case C pickup test', 'rent', 250)::text,
    true);

RESET ROLE;
INSERT INTO public.listing_reviews (listing_id, administrator_id, review_outcome)
SELECT
    current_setting('padaro.test_pickup_listing_c')::bigint,
    (SELECT user_id FROM public.user_accounts WHERE account_role = 'administrator' ORDER BY user_id DESC LIMIT 1),
    'approved'
WHERE NOT EXISTS (
    SELECT 1 FROM public.listing_reviews WHERE listing_id = current_setting('padaro.test_pickup_listing_c')::bigint
);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '92000000-0000-4000-8000-000000000002', true);
SELECT set_config('padaro.test_pickup_req_c',
    public.request_equipment_listing(
        current_setting('padaro.test_pickup_listing_c')::bigint,
        ((CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date + 3),
        ((CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date + 4),
        'rent'
    )::text,
    true);

SELECT set_config('request.jwt.claim.sub', '92000000-0000-4000-8000-000000000001', true);
SELECT public.advance_equipment_request(current_setting('padaro.test_pickup_req_c')::bigint, 'approve');

RESET ROLE;
UPDATE public.equipment_transactions
SET payment_status = 'paid',
    deposit_confirmed_at = CURRENT_TIMESTAMP
WHERE request_id = current_setting('padaro.test_pickup_req_c')::bigint;

-- Simulate pickup day arriving by shifting requested_start_date to today and clearing any stage.
UPDATE public.equipment_requests
SET requested_start_date = (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date,
    requested_end_date = ((CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date + 1)
WHERE request_id = current_setting('padaro.test_pickup_req_c')::bigint;

UPDATE public.equipment_transactions
SET pickup_reminder_stage = NULL,
    return_due_at = (((CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date + 1) + time '23:59') AT TIME ZONE 'Asia/Manila'
WHERE request_id = current_setting('padaro.test_pickup_req_c')::bigint;

DO $$
DECLARE
    first_count integer;
    second_count integer;
BEGIN
    first_count := public.notify_pickup_due_bookings();
    IF first_count <> 1 THEN
        RAISE EXCEPTION 'Expected 1 pre-paid pickup booking notified, got %', first_count;
    END IF;

    second_count := public.notify_pickup_due_bookings();
    IF second_count <> 0 THEN
        RAISE EXCEPTION 'Expected 0 on second run (idempotent ready), got %', second_count;
    END IF;
END;
$$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '92000000-0000-4000-8000-000000000001', true);
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.get_my_notifications(20)
        WHERE action_type = 'pickup_action'
          AND title = 'Ready for pickup: Pickup Rototiller'
          AND action_payload->>'role' = 'owner'
    ) THEN
        RAISE EXCEPTION 'Owner did not receive Ready for pickup notification';
    END IF;
END;
$$;

SELECT set_config('request.jwt.claim.sub', '92000000-0000-4000-8000-000000000002', true);
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.get_my_notifications(20)
        WHERE action_type = 'pickup_action'
          AND title = 'Pickup today: Pickup Rototiller'
          AND action_payload->>'role' = 'renter'
    ) THEN
        RAISE EXCEPTION 'Renter did not receive Pickup today notification';
    END IF;
END;
$$;

ROLLBACK;
