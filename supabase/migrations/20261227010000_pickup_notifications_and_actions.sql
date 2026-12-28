-- Pickup-ready notifications, scheduled pickup reminders, and pickup action RPC.
--
-- 1. Allow 'pickup_action' in notifications.action_type.
-- 2. Track pickup_reminder_stage ('unpaid' | 'ready') on equipment_transactions
--    so scheduled reminders and same-day payment notifications stay idempotent.
-- 3. Update notify_on_equipment_transaction_update() so same-day payments
--    use action_type = 'pickup_action' with role/counterpart metadata.
-- 4. Add notify_pickup_due_bookings() and schedule it hourly via pg_cron.
-- 5. Add get_my_pickup_due_bookings() RPC for the app-open pickup popup.

BEGIN;

-- 1. Allow 'pickup_action' in notifications.action_type.
ALTER TABLE public.notifications
    DROP CONSTRAINT IF EXISTS notifications_action_type_check;

ALTER TABLE public.notifications
    ADD CONSTRAINT notifications_action_type_check
    CHECK (
        action_type IS NULL
        OR action_type IN (
            'auto_arrange_dates',
            'open_schedule',
            'open_chat',
            'open_listing',
            'open_requests',
            'open_inbox',
            'open_profile',
            'open_explore',
            'open_verification',
            'request_new_dates',
            'respond_date_offer',
            'open_jobs',
            'pickup_action'
        )
    );

-- 2. Idempotency stage on equipment_transactions.
ALTER TABLE public.equipment_transactions
    ADD COLUMN IF NOT EXISTS pickup_reminder_stage text
        CHECK (pickup_reminder_stage IS NULL OR pickup_reminder_stage IN ('unpaid', 'ready'));

-- 3. Update transaction trigger so same-day payment sends 'pickup_action'.
CREATE OR REPLACE FUNCTION public.notify_on_equipment_transaction_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    v_requester_id bigint;
    v_listing_id bigint;
    v_owner_id bigint;
    v_item_name text;
    v_owner_name text;
    v_requester_name text;
    v_requested_start_date date;
    v_requested_end_date date;
    v_request_status text;
    v_due_label text;
    v_local_today date := (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date;
    v_is_pickup_due boolean := false;
BEGIN
    SELECT er.requester_id,
           er.listing_id,
           el.owner_id,
           el.item_name,
           er.requested_start_date,
           er.requested_end_date,
           er.request_status
    INTO v_requester_id,
         v_listing_id,
         v_owner_id,
         v_item_name,
         v_requested_start_date,
         v_requested_end_date,
         v_request_status
    FROM public.equipment_requests er
    JOIN public.equipment_listings el ON el.listing_id = er.listing_id
    WHERE er.request_id = NEW.request_id;

    IF v_owner_id IS NULL THEN
        RETURN NEW;
    END IF;

    SELECT ua.full_name INTO v_owner_name
    FROM public.user_accounts ua
    WHERE ua.user_id = v_owner_id;

    SELECT ua.full_name INTO v_requester_name
    FROM public.user_accounts ua
    WHERE ua.user_id = v_requester_id;

    v_owner_name := coalesce(v_owner_name, 'The owner');
    v_requester_name := coalesce(v_requester_name, 'The borrower');

    IF OLD.payment_status IS DISTINCT FROM NEW.payment_status AND NEW.payment_status = 'paid' THEN
        v_is_pickup_due := v_request_status = 'approved'
            AND v_local_today >= v_requested_start_date
            AND CURRENT_TIMESTAMP <= NEW.return_due_at
            AND NEW.transaction_status = 'awaiting_release';

        PERFORM public.enqueue_notification(
            v_owner_id,
            'user',
            'payment',
            'Payment received: ' || v_item_name,
            CASE
                WHEN v_is_pickup_due THEN
                    v_requester_name || ' completed payment for ' || v_item_name || '. Pickup is due today — tap to release the item.'
                ELSE
                    v_requester_name || ' completed payment for ' || v_item_name || '. You can now release the item at handover.'
            END,
            NULL,
            CASE WHEN v_is_pickup_due THEN 'pickup_action' ELSE 'open_inbox' END,
            CASE
                WHEN v_is_pickup_due THEN
                    jsonb_build_object(
                        'request_id', NEW.request_id,
                        'listing_id', v_listing_id,
                        'listing_name', v_item_name,
                        'counterpart_name', v_requester_name,
                        'role', 'owner'
                    )
                ELSE
                    jsonb_build_object(
                        'request_id', NEW.request_id,
                        'listing_id', v_listing_id,
                        'listing_name', v_item_name
                    )
            END,
            v_requester_id,
            v_is_pickup_due
        );
        PERFORM public.enqueue_notification(
            v_requester_id,
            'user',
            'payment',
            'Payment confirmed: ' || v_item_name,
            CASE
                WHEN v_is_pickup_due THEN
                    'Your payment for ' || v_item_name || ' is confirmed and pickup is ready today. Tap to open pickup actions.'
                ELSE
                    'Your payment for ' || v_item_name || ' is confirmed. Coordinate pickup in your active request pass.'
            END,
            NULL,
            CASE WHEN v_is_pickup_due THEN 'pickup_action' ELSE 'open_requests' END,
            CASE
                WHEN v_is_pickup_due THEN
                    jsonb_build_object(
                        'request_id', NEW.request_id,
                        'listing_id', v_listing_id,
                        'listing_name', v_item_name,
                        'counterpart_name', v_owner_name,
                        'role', 'renter'
                    )
                ELSE
                    jsonb_build_object(
                        'request_id', NEW.request_id,
                        'listing_id', v_listing_id,
                        'listing_name', v_item_name
                    )
            END,
            NULL,
            v_is_pickup_due
        );

        IF v_is_pickup_due THEN
            UPDATE public.equipment_transactions
            SET pickup_reminder_stage = 'ready'
            WHERE request_id = NEW.request_id
              AND pickup_reminder_stage IS DISTINCT FROM 'ready';
        END IF;
    END IF;

    IF OLD.transaction_status IS DISTINCT FROM NEW.transaction_status AND NEW.transaction_status = 'released' THEN
        v_due_label := to_char(NEW.return_due_at AT TIME ZONE 'Asia/Manila', 'Mon FMDD, YYYY');
        PERFORM public.enqueue_notification(
            v_requester_id,
            'user',
            'booking_request',
            'Item released: ' || v_item_name,
            'Handover confirmed. Please return ' || v_item_name || ' on or before ' || v_due_label || '.',
            NULL,
            'open_requests',
            jsonb_build_object(
                'request_id', NEW.request_id,
                'listing_id', v_listing_id,
                'listing_name', v_item_name
            ),
            v_owner_id
        );
    END IF;

    IF OLD.early_return_requested_at IS NULL AND NEW.early_return_requested_at IS NOT NULL THEN
        PERFORM public.enqueue_notification(
            v_owner_id,
            'user',
            'booking_request',
            'Early return requested: ' || v_item_name,
            v_requester_name || ' requested an early return for ' || v_item_name || '. Review and confirm handover in Inbox.',
            NULL,
            'open_inbox',
            jsonb_build_object(
                'request_id', NEW.request_id,
                'listing_id', v_listing_id,
                'listing_name', v_item_name
            ),
            v_requester_id
        );
    END IF;

    IF OLD.transaction_status IS DISTINCT FROM NEW.transaction_status AND NEW.transaction_status = 'returned' THEN
        PERFORM public.enqueue_notification(
            v_requester_id,
            'user',
            'booking_request',
            'Return confirmed: ' || v_item_name,
            'The owner confirmed the return of ' || v_item_name || '. Your refundable deposit and Trust Points have been updated.',
            NULL,
            'open_requests',
            jsonb_build_object(
                'request_id', NEW.request_id,
                'listing_id', v_listing_id,
                'listing_name', v_item_name
            ),
            v_owner_id
        );
    END IF;

    RETURN NEW;
END;
$$;

-- 4. Scheduled job function: notify bookings whose pickup date has arrived.
CREATE OR REPLACE FUNCTION public.notify_pickup_due_bookings()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    local_today date := (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date;
    processed_count integer := 0;
    rec record;
    v_date_range text;
BEGIN
    FOR rec IN
        SELECT et.request_id,
               er.listing_id,
               er.requester_id,
               el.owner_id,
               el.item_name,
               er.requested_start_date,
               er.requested_end_date,
               et.deposit_confirmed_at,
               coalesce(owner_ua.full_name, 'The owner') AS owner_name,
               coalesce(req_ua.full_name, 'The renter') AS requester_name
        FROM public.equipment_transactions et
        JOIN public.equipment_requests er ON er.request_id = et.request_id
        JOIN public.equipment_listings el ON el.listing_id = er.listing_id
        LEFT JOIN public.user_accounts owner_ua ON owner_ua.user_id = el.owner_id
        LEFT JOIN public.user_accounts req_ua ON req_ua.user_id = er.requester_id
        WHERE er.request_status = 'approved'
          AND et.transaction_status = 'awaiting_release'
          AND er.requested_start_date <= local_today
          AND CURRENT_TIMESTAMP <= et.return_due_at
          AND (
              (et.deposit_confirmed_at IS NOT NULL AND et.pickup_reminder_stage IS DISTINCT FROM 'ready')
              OR (et.deposit_confirmed_at IS NULL AND et.pickup_reminder_stage IS NULL)
          )
        ORDER BY er.requested_start_date ASC, et.request_id ASC
        FOR UPDATE OF et SKIP LOCKED
    LOOP
        v_date_range := public.format_padaro_date_range(rec.requested_start_date, rec.requested_end_date);

        IF rec.deposit_confirmed_at IS NOT NULL THEN
            PERFORM public.enqueue_notification(
                rec.owner_id,
                'user',
                'booking_request',
                'Ready for pickup: ' || rec.item_name,
                rec.requester_name || '''s rental starts today (' || v_date_range || '). Open to release the item or message the renter.',
                NULL,
                'pickup_action',
                jsonb_build_object(
                    'request_id', rec.request_id,
                    'listing_id', rec.listing_id,
                    'listing_name', rec.item_name,
                    'counterpart_name', rec.requester_name,
                    'role', 'owner'
                ),
                rec.requester_id,
                true
            );

            PERFORM public.enqueue_notification(
                rec.requester_id,
                'user',
                'booking_request',
                'Pickup today: ' || rec.item_name,
                'Your rental of ' || rec.item_name || ' (' || v_date_range || ') is ready for pickup. Meet ' || rec.owner_name || ' to receive the item.',
                NULL,
                'pickup_action',
                jsonb_build_object(
                    'request_id', rec.request_id,
                    'listing_id', rec.listing_id,
                    'listing_name', rec.item_name,
                    'counterpart_name', rec.owner_name,
                    'role', 'renter'
                ),
                rec.owner_id,
                true
            );

            UPDATE public.equipment_transactions
            SET pickup_reminder_stage = 'ready'
            WHERE request_id = rec.request_id;
        ELSE
            PERFORM public.enqueue_notification(
                rec.requester_id,
                'user',
                'booking_request',
                'Pickup today — deposit needed: ' || rec.item_name,
                'Your rental (' || v_date_range || ') starts today. Settle your deposit now so ' || rec.owner_name || ' can release the item.',
                NULL,
                'pickup_action',
                jsonb_build_object(
                    'request_id', rec.request_id,
                    'listing_id', rec.listing_id,
                    'listing_name', rec.item_name,
                    'counterpart_name', rec.owner_name,
                    'role', 'renter'
                ),
                rec.owner_id,
                true
            );

            UPDATE public.equipment_transactions
            SET pickup_reminder_stage = 'unpaid'
            WHERE request_id = rec.request_id;
        END IF;

        processed_count := processed_count + 1;
    END LOOP;

    RETURN processed_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notify_pickup_due_bookings() FROM PUBLIC, anon, authenticated;

-- 5. Schedule hourly pickup reminder job when pg_cron is available.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_available_extensions WHERE name = 'pg_cron') THEN
        RAISE NOTICE 'pg_cron unavailable: padaro-notify-pickup-due was not scheduled';
        RETURN;
    END IF;

    CREATE EXTENSION IF NOT EXISTS pg_cron;

    PERFORM cron.unschedule(jobname) FROM cron.job
    WHERE jobname = 'padaro-notify-pickup-due';

    PERFORM cron.schedule(
        'padaro-notify-pickup-due',
        '0 * * * *',
        'SELECT public.notify_pickup_due_bookings()'
    );
END;
$$;

-- 6. RPC for active pickup-due bookings shown on app open.
CREATE OR REPLACE FUNCTION public.get_my_pickup_due_bookings()
RETURNS TABLE (
    request_id bigint,
    listing_id bigint,
    item_name text,
    is_owner boolean,
    counterpart_name text,
    requested_start_date date,
    requested_end_date date,
    deposit_confirmed_at timestamptz,
    payment_status text,
    pickup_location text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    v_user_id bigint := public.active_resident_id();
    v_local_today date := (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT
        er.request_id,
        er.listing_id,
        el.item_name,
        (el.owner_id = v_user_id) AS is_owner,
        CASE
            WHEN el.owner_id = v_user_id THEN req_ua.full_name
            ELSE owner_ua.full_name
        END AS counterpart_name,
        er.requested_start_date,
        er.requested_end_date,
        et.deposit_confirmed_at,
        et.payment_status,
        el.pickup_location
    FROM public.equipment_transactions et
    JOIN public.equipment_requests er ON er.request_id = et.request_id
    JOIN public.equipment_listings el ON el.listing_id = er.listing_id
    LEFT JOIN public.user_accounts owner_ua ON owner_ua.user_id = el.owner_id
    LEFT JOIN public.user_accounts req_ua ON req_ua.user_id = er.requester_id
    WHERE er.request_status = 'approved'
      AND et.transaction_status = 'awaiting_release'
      AND er.requested_start_date <= v_local_today
      AND CURRENT_TIMESTAMP <= et.return_due_at
      AND (el.owner_id = v_user_id OR er.requester_id = v_user_id)
    ORDER BY
        (el.owner_id = v_user_id AND et.deposit_confirmed_at IS NOT NULL) DESC,
        (er.requester_id = v_user_id AND et.deposit_confirmed_at IS NULL) DESC,
        er.requested_start_date ASC,
        er.request_id ASC;
END;
$$;

REVOKE ALL ON FUNCTION public.get_my_pickup_due_bookings() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_pickup_due_bookings() TO authenticated;

COMMIT;
