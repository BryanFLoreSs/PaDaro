-- Restore 'request_new_dates' and 'respond_date_offer' on notifications_action_type_check
-- alongside 'open_jobs' (omitted when 20261223000000_farm_jobs_marketplace.sql rebuilt the constraint).

BEGIN;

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
            'open_jobs'
        )
    );

COMMIT;
