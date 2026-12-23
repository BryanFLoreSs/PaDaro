-- Farm Jobs marketplace: job postings for cultivating, harvesting, planting,
-- weeding, hauling, and equipment operation; farmer applications, hiring,
-- participant-only chat, staff moderation, and notifications.

BEGIN;

-- =============================================================================
-- 1. Tables
-- =============================================================================

CREATE TABLE public.farm_jobs (
    job_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    poster_id bigint NOT NULL REFERENCES public.user_accounts (user_id),
    title text NOT NULL CHECK (btrim(title) <> '' AND char_length(btrim(title)) <= 120),
    description text NOT NULL CHECK (btrim(description) <> '' AND char_length(btrim(description)) <= 2000),
    task_type text NOT NULL CHECK (
        task_type IN (
            'equipment_operator',
            'cultivating',
            'harvesting',
            'planting',
            'weeding',
            'hauling'
        )
    ),
    crop_type text CHECK (crop_type IS NULL OR char_length(btrim(crop_type)) <= 80),
    location_text text NOT NULL CHECK (btrim(location_text) <> '' AND char_length(btrim(location_text)) <= 200),
    location_lat double precision CHECK (location_lat IS NULL OR (location_lat >= -90 AND location_lat <= 90)),
    location_lng double precision CHECK (location_lng IS NULL OR (location_lng >= -180 AND location_lng <= 180)),
    work_start_date date NOT NULL,
    work_end_date date NOT NULL,
    workers_needed integer NOT NULL DEFAULT 1 CHECK (workers_needed >= 1 AND workers_needed <= 200),
    pay_rate numeric(12, 2) NOT NULL CHECK (pay_rate > 0 AND pay_rate <> 'NaN'::numeric),
    pay_unit text NOT NULL CHECK (pay_unit IN ('day', 'hectare', 'sack', 'fixed')),
    job_status text NOT NULL DEFAULT 'open' CHECK (job_status IN ('open', 'filled', 'closed', 'cancelled')),
    moderation_status text NOT NULL DEFAULT 'approved' CHECK (moderation_status IN ('approved', 'flagged', 'removed')),
    moderation_notes text CHECK (moderation_notes IS NULL OR char_length(btrim(moderation_notes)) <= 500),
    moderated_by bigint REFERENCES public.user_accounts (user_id),
    moderated_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK ((location_lat IS NULL) = (location_lng IS NULL)),
    CHECK (isfinite(work_start_date) AND isfinite(work_end_date) AND work_start_date <= work_end_date)
);

CREATE INDEX farm_jobs_browse_idx
    ON public.farm_jobs (job_status, moderation_status, work_start_date, created_at DESC);

CREATE INDEX farm_jobs_poster_idx
    ON public.farm_jobs (poster_id, created_at DESC);

CREATE INDEX farm_jobs_task_type_idx
    ON public.farm_jobs (task_type);

CREATE TABLE public.farm_job_applications (
    application_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_id bigint NOT NULL REFERENCES public.farm_jobs (job_id) ON DELETE CASCADE,
    applicant_id bigint NOT NULL REFERENCES public.user_accounts (user_id),
    note text CHECK (note IS NULL OR char_length(btrim(note)) <= 1000),
    application_status text NOT NULL DEFAULT 'pending'
        CHECK (application_status IN ('pending', 'accepted', 'declined', 'withdrawn')),
    submitted_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    decided_at timestamptz,
    UNIQUE (job_id, applicant_id),
    CHECK (
        (application_status = 'pending' AND decided_at IS NULL)
        OR (application_status IN ('accepted', 'declined', 'withdrawn') AND decided_at IS NOT NULL)
    )
);

CREATE INDEX farm_job_applications_job_status_idx
    ON public.farm_job_applications (job_id, application_status);

CREATE INDEX farm_job_applications_applicant_idx
    ON public.farm_job_applications (applicant_id, submitted_at DESC);

CREATE TABLE public.farm_job_messages (
    message_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    application_id bigint NOT NULL REFERENCES public.farm_job_applications (application_id) ON DELETE CASCADE,
    sender_id bigint NOT NULL REFERENCES public.user_accounts (user_id),
    body text NOT NULL CHECK (btrim(body) <> '' AND char_length(body) <= 1000),
    created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX farm_job_messages_app_created_idx
    ON public.farm_job_messages (application_id, created_at, message_id);

-- =============================================================================
-- 2. RLS & Table Privileges
-- =============================================================================

ALTER TABLE public.farm_jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.farm_job_applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.farm_job_messages ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.farm_jobs FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.farm_job_applications FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.farm_job_messages FROM PUBLIC, anon, authenticated;

GRANT ALL ON TABLE public.farm_jobs TO service_role;
GRANT ALL ON TABLE public.farm_job_applications TO service_role;
GRANT ALL ON TABLE public.farm_job_messages TO service_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO service_role;

-- =============================================================================
-- 3. Notifications Constraint Expansion
-- =============================================================================

DO $$
DECLARE
    constraint_name text;
BEGIN
    SELECT c.conname INTO constraint_name
    FROM pg_constraint AS c
    JOIN pg_class AS t ON t.oid = c.conrelid
    JOIN pg_namespace AS n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'notifications'
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ILIKE '%category%';

    IF constraint_name IS NOT NULL THEN
        EXECUTE format('ALTER TABLE public.notifications DROP CONSTRAINT %I', constraint_name);
    END IF;
END $$;

ALTER TABLE public.notifications
    ADD CONSTRAINT notifications_category_check
    CHECK (
        category IN (
            'id_verification',
            'listing_review',
            'booking_request',
            'schedule',
            'message',
            'promotion',
            'overdue_alert',
            'payment',
            'announcement',
            'system',
            'farm_job'
        )
    );

DO $$
DECLARE
    constraint_name text;
BEGIN
    SELECT c.conname INTO constraint_name
    FROM pg_constraint AS c
    JOIN pg_class AS t ON t.oid = c.conrelid
    JOIN pg_namespace AS n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'notifications'
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ILIKE '%action_type%';

    IF constraint_name IS NOT NULL THEN
        EXECUTE format('ALTER TABLE public.notifications DROP CONSTRAINT %I', constraint_name);
    END IF;
END $$;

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
            'open_jobs'
        )
    );

-- =============================================================================
-- 4. RPC Functions
-- =============================================================================

CREATE OR REPLACE FUNCTION public.browse_farm_jobs(
    search_text text DEFAULT '',
    target_task_type text DEFAULT NULL,
    target_pay_unit text DEFAULT NULL,
    from_date date DEFAULT NULL
)
RETURNS TABLE (
    job_id bigint,
    poster_id bigint,
    poster_name text,
    title text,
    description text,
    task_type text,
    crop_type text,
    location_text text,
    location_lat double precision,
    location_lng double precision,
    work_start_date date,
    work_end_date date,
    workers_needed integer,
    pay_rate numeric,
    pay_unit text,
    job_status text,
    accepted_count bigint,
    applicant_count bigint,
    is_mine boolean,
    my_application_id bigint,
    my_application_status text,
    created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.signed_in_active_resident_id();
    cleaned_search text := lower(coalesce(btrim(search_text), ''));
    cleaned_task text := NULLIF(btrim(coalesce(target_task_type, '')), '');
    cleaned_unit text := NULLIF(btrim(coalesce(target_pay_unit, '')), '');
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Active resident required' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        j.job_id,
        j.poster_id,
        poster.full_name AS poster_name,
        j.title,
        j.description,
        j.task_type,
        j.crop_type,
        j.location_text,
        j.location_lat,
        j.location_lng,
        j.work_start_date,
        j.work_end_date,
        j.workers_needed,
        j.pay_rate,
        j.pay_unit,
        j.job_status,
        count(app.application_id) FILTER (WHERE app.application_status = 'accepted') AS accepted_count,
        count(app.application_id) FILTER (WHERE app.application_status <> 'withdrawn') AS applicant_count,
        (j.poster_id = resident) AS is_mine,
        my_app.application_id AS my_application_id,
        my_app.application_status AS my_application_status,
        j.created_at
    FROM public.farm_jobs j
    JOIN public.user_accounts poster ON poster.user_id = j.poster_id
    LEFT JOIN public.farm_job_applications app ON app.job_id = j.job_id
    LEFT JOIN public.farm_job_applications my_app
        ON my_app.job_id = j.job_id AND my_app.applicant_id = resident
    WHERE j.job_status = 'open'
      AND j.moderation_status = 'approved'
      AND poster.account_status = 'active'
      AND (cleaned_task IS NULL OR j.task_type = cleaned_task)
      AND (cleaned_unit IS NULL OR j.pay_unit = cleaned_unit)
      AND (from_date IS NULL OR j.work_end_date >= from_date)
      AND (
          cleaned_search = ''
          OR strpos(
              lower(
                  j.title || ' ' || j.description || ' ' ||
                  coalesce(j.crop_type, '') || ' ' || j.location_text
              ),
              cleaned_search
          ) > 0
      )
    GROUP BY
        j.job_id,
        poster.full_name,
        my_app.application_id,
        my_app.application_status
    ORDER BY j.work_start_date ASC, j.created_at DESC, j.job_id DESC
    LIMIT 100;
END;
$$;

REVOKE ALL ON FUNCTION public.browse_farm_jobs(text, text, text, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.browse_farm_jobs(text, text, text, date) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_farm_job(
    job_title text,
    job_description text,
    job_task_type text,
    job_crop_type text,
    job_location_text text,
    job_work_start_date date,
    job_work_end_date date,
    job_workers_needed integer,
    job_pay_rate numeric,
    job_pay_unit text,
    job_location_lat double precision DEFAULT NULL,
    job_location_lng double precision DEFAULT NULL
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.active_resident_id();
    cleaned_title text := btrim(coalesce(job_title, ''));
    cleaned_desc text := btrim(coalesce(job_description, ''));
    cleaned_crop text := NULLIF(btrim(coalesce(job_crop_type, '')), '');
    cleaned_location text := btrim(coalesce(job_location_text, ''));
    result_id bigint;
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Verified resident required' USING ERRCODE = '42501';
    END IF;

    IF cleaned_title = '' OR char_length(cleaned_title) > 120 THEN
        RAISE EXCEPTION 'Job title must be between 1 and 120 characters' USING ERRCODE = '22023';
    END IF;

    IF cleaned_desc = '' OR char_length(cleaned_desc) > 2000 THEN
        RAISE EXCEPTION 'Job description must be between 1 and 2000 characters' USING ERRCODE = '22023';
    END IF;

    IF job_task_type NOT IN ('equipment_operator', 'cultivating', 'harvesting', 'planting', 'weeding', 'hauling') THEN
        RAISE EXCEPTION 'Invalid farm job task type' USING ERRCODE = '22023';
    END IF;

    IF cleaned_crop IS NOT NULL AND char_length(cleaned_crop) > 80 THEN
        RAISE EXCEPTION 'Crop type must be 80 characters or fewer' USING ERRCODE = '22023';
    END IF;

    IF cleaned_location = '' OR char_length(cleaned_location) > 200 THEN
        RAISE EXCEPTION 'Job location must be between 1 and 200 characters' USING ERRCODE = '22023';
    END IF;

    IF (job_location_lat IS NULL) <> (job_location_lng IS NULL) THEN
        RAISE EXCEPTION 'Location latitude and longitude must both be provided' USING ERRCODE = '22023';
    END IF;

    IF job_location_lat IS NOT NULL AND NOT (job_location_lat >= -90 AND job_location_lat <= 90) THEN
        RAISE EXCEPTION 'Location latitude must be between -90 and 90' USING ERRCODE = '22023';
    END IF;

    IF job_location_lng IS NOT NULL AND NOT (job_location_lng >= -180 AND job_location_lng <= 180) THEN
        RAISE EXCEPTION 'Location longitude must be between -180 and 180' USING ERRCODE = '22023';
    END IF;

    IF job_work_start_date IS NULL OR job_work_end_date IS NULL
       OR NOT isfinite(job_work_start_date) OR NOT isfinite(job_work_end_date)
       OR job_work_start_date > job_work_end_date THEN
        RAISE EXCEPTION 'Work end date must be on or after start date' USING ERRCODE = '22023';
    END IF;

    IF job_workers_needed IS NULL OR job_workers_needed < 1 OR job_workers_needed > 200 THEN
        RAISE EXCEPTION 'Workers needed must be between 1 and 200' USING ERRCODE = '22023';
    END IF;

    IF job_pay_rate IS NULL OR job_pay_rate <= 0 OR job_pay_rate = 'NaN'::numeric THEN
        RAISE EXCEPTION 'Pay rate must be greater than zero' USING ERRCODE = '22023';
    END IF;

    IF job_pay_unit NOT IN ('day', 'hectare', 'sack', 'fixed') THEN
        RAISE EXCEPTION 'Invalid pay unit' USING ERRCODE = '22023';
    END IF;

    INSERT INTO public.farm_jobs (
        poster_id,
        title,
        description,
        task_type,
        crop_type,
        location_text,
        location_lat,
        location_lng,
        work_start_date,
        work_end_date,
        workers_needed,
        pay_rate,
        pay_unit
    )
    VALUES (
        resident,
        cleaned_title,
        cleaned_desc,
        job_task_type,
        cleaned_crop,
        cleaned_location,
        job_location_lat,
        job_location_lng,
        job_work_start_date,
        job_work_end_date,
        job_workers_needed,
        round(job_pay_rate, 2),
        job_pay_unit
    )
    RETURNING job_id INTO result_id;

    RETURN result_id;
END;
$$;

REVOKE ALL ON FUNCTION public.create_farm_job(text, text, text, text, text, date, date, integer, numeric, text, double precision, double precision) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_farm_job(text, text, text, text, text, date, date, integer, numeric, text, double precision, double precision) TO authenticated;

CREATE OR REPLACE FUNCTION public.update_farm_job_status(
    target_job_id bigint,
    next_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.active_resident_id();
    updated_count integer;
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Verified resident required' USING ERRCODE = '42501';
    END IF;

    IF next_status NOT IN ('open', 'filled', 'closed', 'cancelled') THEN
        RAISE EXCEPTION 'Invalid job status' USING ERRCODE = '22023';
    END IF;

    UPDATE public.farm_jobs
    SET job_status = next_status,
        updated_at = CURRENT_TIMESTAMP
    WHERE job_id = target_job_id
      AND poster_id = resident;

    GET DIAGNOSTICS updated_count = ROW_COUNT;
    IF updated_count = 0 THEN
        RAISE EXCEPTION 'Farm job not found or not owned by caller' USING ERRCODE = '42501';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.update_farm_job_status(bigint, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_farm_job_status(bigint, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_my_posted_farm_jobs()
RETURNS TABLE (
    job_id bigint,
    title text,
    description text,
    task_type text,
    crop_type text,
    location_text text,
    location_lat double precision,
    location_lng double precision,
    work_start_date date,
    work_end_date date,
    workers_needed integer,
    pay_rate numeric,
    pay_unit text,
    job_status text,
    moderation_status text,
    moderation_notes text,
    applicant_count bigint,
    pending_count bigint,
    accepted_count bigint,
    created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.signed_in_active_resident_id();
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Active resident required' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        j.job_id,
        j.title,
        j.description,
        j.task_type,
        j.crop_type,
        j.location_text,
        j.location_lat,
        j.location_lng,
        j.work_start_date,
        j.work_end_date,
        j.workers_needed,
        j.pay_rate,
        j.pay_unit,
        j.job_status,
        j.moderation_status,
        j.moderation_notes,
        count(app.application_id) FILTER (WHERE app.application_status <> 'withdrawn') AS applicant_count,
        count(app.application_id) FILTER (WHERE app.application_status = 'pending') AS pending_count,
        count(app.application_id) FILTER (WHERE app.application_status = 'accepted') AS accepted_count,
        j.created_at
    FROM public.farm_jobs j
    LEFT JOIN public.farm_job_applications app ON app.job_id = j.job_id
    WHERE j.poster_id = resident
    GROUP BY j.job_id
    ORDER BY j.created_at DESC, j.job_id DESC
    LIMIT 100;
END;
$$;

REVOKE ALL ON FUNCTION public.list_my_posted_farm_jobs() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_my_posted_farm_jobs() TO authenticated;

CREATE OR REPLACE FUNCTION public.apply_to_farm_job(
    target_job_id bigint,
    application_note text DEFAULT NULL
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.active_resident_id();
    v_job public.farm_jobs%ROWTYPE;
    v_existing public.farm_job_applications%ROWTYPE;
    cleaned_note text := NULLIF(btrim(coalesce(application_note, '')), '');
    result_id bigint;
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Verified resident required' USING ERRCODE = '42501';
    END IF;

    IF cleaned_note IS NOT NULL AND char_length(cleaned_note) > 1000 THEN
        RAISE EXCEPTION 'Application note must be 1000 characters or fewer' USING ERRCODE = '22023';
    END IF;

    SELECT * INTO v_job
    FROM public.farm_jobs
    WHERE job_id = target_job_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Farm job not found' USING ERRCODE = 'P0002';
    END IF;

    IF v_job.poster_id = resident THEN
        RAISE EXCEPTION 'You cannot apply to your own farm job' USING ERRCODE = '22023';
    END IF;

    IF v_job.job_status <> 'open' OR v_job.moderation_status <> 'approved' THEN
        RAISE EXCEPTION 'This farm job is no longer accepting applications' USING ERRCODE = '22023';
    END IF;

    SELECT * INTO v_existing
    FROM public.farm_job_applications
    WHERE job_id = target_job_id
      AND applicant_id = resident
    FOR UPDATE;

    IF FOUND THEN
        IF v_existing.application_status = 'withdrawn' THEN
            UPDATE public.farm_job_applications
            SET application_status = 'pending',
                note = cleaned_note,
                submitted_at = CURRENT_TIMESTAMP,
                decided_at = NULL
            WHERE application_id = v_existing.application_id
            RETURNING application_id INTO result_id;
            RETURN result_id;
        ELSE
            RAISE EXCEPTION 'You have already applied to this farm job' USING ERRCODE = '23505';
        END IF;
    END IF;

    INSERT INTO public.farm_job_applications (
        job_id,
        applicant_id,
        note
    )
    VALUES (
        target_job_id,
        resident,
        cleaned_note
    )
    RETURNING application_id INTO result_id;

    RETURN result_id;
END;
$$;

REVOKE ALL ON FUNCTION public.apply_to_farm_job(bigint, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.apply_to_farm_job(bigint, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.withdraw_farm_job_application(
    target_application_id bigint
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.active_resident_id();
    v_app public.farm_job_applications%ROWTYPE;
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Verified resident required' USING ERRCODE = '42501';
    END IF;

    SELECT * INTO v_app
    FROM public.farm_job_applications
    WHERE application_id = target_application_id
      AND applicant_id = resident
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Application not found' USING ERRCODE = 'P0002';
    END IF;

    IF v_app.application_status <> 'pending' THEN
        RAISE EXCEPTION 'Only pending applications can be withdrawn' USING ERRCODE = '22023';
    END IF;

    UPDATE public.farm_job_applications
    SET application_status = 'withdrawn',
        decided_at = CURRENT_TIMESTAMP
    WHERE application_id = target_application_id;
END;
$$;

REVOKE ALL ON FUNCTION public.withdraw_farm_job_application(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.withdraw_farm_job_application(bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.decide_farm_job_application(
    target_application_id bigint,
    decision text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.active_resident_id();
    v_app public.farm_job_applications%ROWTYPE;
    v_job public.farm_jobs%ROWTYPE;
    v_accepted_count integer;
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Verified resident required' USING ERRCODE = '42501';
    END IF;

    IF decision NOT IN ('accepted', 'declined') THEN
        RAISE EXCEPTION 'Decision must be accepted or declined' USING ERRCODE = '22023';
    END IF;

    SELECT * INTO v_app
    FROM public.farm_job_applications
    WHERE application_id = target_application_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Application not found' USING ERRCODE = 'P0002';
    END IF;

    SELECT * INTO v_job
    FROM public.farm_jobs
    WHERE job_id = v_app.job_id
    FOR UPDATE;

    IF v_job.poster_id <> resident THEN
        RAISE EXCEPTION 'Only the job poster can decide applications' USING ERRCODE = '42501';
    END IF;

    SELECT * INTO v_app
    FROM public.farm_job_applications
    WHERE application_id = target_application_id
    FOR UPDATE;

    IF v_app.application_status <> 'pending' THEN
        RAISE EXCEPTION 'Only pending applications can be decided' USING ERRCODE = '22023';
    END IF;

    IF decision = 'accepted' THEN
        SELECT count(*)::integer INTO v_accepted_count
        FROM public.farm_job_applications
        WHERE job_id = v_job.job_id
          AND application_status = 'accepted';

        IF v_accepted_count >= v_job.workers_needed THEN
            RAISE EXCEPTION 'All worker slots for this job are already filled' USING ERRCODE = '22023';
        END IF;

        UPDATE public.farm_job_applications
        SET application_status = 'accepted',
            decided_at = CURRENT_TIMESTAMP
        WHERE application_id = target_application_id;

        IF v_accepted_count + 1 >= v_job.workers_needed THEN
            UPDATE public.farm_jobs
            SET job_status = 'filled',
                updated_at = CURRENT_TIMESTAMP
            WHERE job_id = v_job.job_id;
        END IF;
    ELSE
        UPDATE public.farm_job_applications
        SET application_status = 'declined',
            decided_at = CURRENT_TIMESTAMP
        WHERE application_id = target_application_id;
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.decide_farm_job_application(bigint, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.decide_farm_job_application(bigint, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_farm_job_applicants(
    target_job_id bigint
)
RETURNS TABLE (
    application_id bigint,
    job_id bigint,
    applicant_id bigint,
    applicant_name text,
    note text,
    application_status text,
    submitted_at timestamptz,
    decided_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.signed_in_active_resident_id();
    v_poster_id bigint;
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Active resident required' USING ERRCODE = '42501';
    END IF;

    SELECT j.poster_id INTO v_poster_id
    FROM public.farm_jobs j
    WHERE j.job_id = target_job_id;

    IF v_poster_id IS NULL OR v_poster_id <> resident THEN
        RAISE EXCEPTION 'Only the job poster can view applicants' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        app.application_id,
        app.job_id,
        app.applicant_id,
        ua.full_name AS applicant_name,
        app.note,
        app.application_status,
        app.submitted_at,
        app.decided_at
    FROM public.farm_job_applications app
    JOIN public.user_accounts ua ON ua.user_id = app.applicant_id
    WHERE app.job_id = target_job_id
      AND app.application_status <> 'withdrawn'
    ORDER BY
        CASE app.application_status
            WHEN 'pending' THEN 0
            WHEN 'accepted' THEN 1
            ELSE 2
        END,
        app.submitted_at DESC;
END;
$$;

REVOKE ALL ON FUNCTION public.list_farm_job_applicants(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_farm_job_applicants(bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_my_farm_job_applications()
RETURNS TABLE (
    application_id bigint,
    job_id bigint,
    job_title text,
    task_type text,
    crop_type text,
    location_text text,
    location_lat double precision,
    location_lng double precision,
    work_start_date date,
    work_end_date date,
    pay_rate numeric,
    pay_unit text,
    job_status text,
    poster_name text,
    note text,
    application_status text,
    submitted_at timestamptz,
    decided_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.signed_in_active_resident_id();
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Active resident required' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        app.application_id,
        j.job_id,
        j.title AS job_title,
        j.task_type,
        j.crop_type,
        j.location_text,
        j.location_lat,
        j.location_lng,
        j.work_start_date,
        j.work_end_date,
        j.pay_rate,
        j.pay_unit,
        j.job_status,
        poster.full_name AS poster_name,
        app.note,
        app.application_status,
        app.submitted_at,
        app.decided_at
    FROM public.farm_job_applications app
    JOIN public.farm_jobs j ON j.job_id = app.job_id
    JOIN public.user_accounts poster ON poster.user_id = j.poster_id
    WHERE app.applicant_id = resident
    ORDER BY app.submitted_at DESC, app.application_id DESC
    LIMIT 100;
END;
$$;

REVOKE ALL ON FUNCTION public.list_my_farm_job_applications() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_my_farm_job_applications() TO authenticated;

CREATE OR REPLACE FUNCTION public.list_farm_job_messages(
    target_application_id bigint
)
RETURNS TABLE (
    message_id bigint,
    application_id bigint,
    sender_id bigint,
    sender_name text,
    is_mine boolean,
    body text,
    created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.signed_in_active_resident_id();
    is_participant boolean;
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Active resident required' USING ERRCODE = '42501';
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.farm_job_applications app
        JOIN public.farm_jobs j ON j.job_id = app.job_id
        WHERE app.application_id = target_application_id
          AND (app.applicant_id = resident OR j.poster_id = resident)
    ) INTO is_participant;

    IF NOT is_participant THEN
        RAISE EXCEPTION 'Only job chat participants can view messages' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        m.message_id,
        m.application_id,
        m.sender_id,
        ua.full_name AS sender_name,
        (m.sender_id = resident) AS is_mine,
        m.body,
        m.created_at
    FROM public.farm_job_messages m
    JOIN public.user_accounts ua ON ua.user_id = m.sender_id
    WHERE m.application_id = target_application_id
    ORDER BY m.created_at ASC, m.message_id ASC
    LIMIT 200;
END;
$$;

REVOKE ALL ON FUNCTION public.list_farm_job_messages(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_farm_job_messages(bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.send_farm_job_message(
    target_application_id bigint,
    message_body text
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.active_resident_id();
    cleaned_body text := btrim(coalesce(message_body, ''));
    is_participant boolean;
    result_id bigint;
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Verified resident required' USING ERRCODE = '42501';
    END IF;

    IF cleaned_body = '' OR char_length(cleaned_body) > 1000 THEN
        RAISE EXCEPTION 'Message must be between 1 and 1000 characters' USING ERRCODE = '22023';
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.farm_job_applications app
        JOIN public.farm_jobs j ON j.job_id = app.job_id
        WHERE app.application_id = target_application_id
          AND (app.applicant_id = resident OR j.poster_id = resident)
    ) INTO is_participant;

    IF NOT is_participant THEN
        RAISE EXCEPTION 'Only job chat participants can send messages' USING ERRCODE = '42501';
    END IF;

    INSERT INTO public.farm_job_messages (
        application_id,
        sender_id,
        body
    )
    VALUES (
        target_application_id,
        resident,
        cleaned_body
    )
    RETURNING message_id INTO result_id;

    RETURN result_id;
END;
$$;

REVOKE ALL ON FUNCTION public.send_farm_job_message(bigint, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_farm_job_message(bigint, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.staff_list_farm_jobs(
    status_filter text DEFAULT 'all',
    page_limit integer DEFAULT 200,
    page_offset integer DEFAULT 0
)
RETURNS TABLE (
    job_id bigint,
    poster_id bigint,
    poster_name text,
    poster_email text,
    title text,
    description text,
    task_type text,
    crop_type text,
    location_text text,
    work_start_date date,
    work_end_date date,
    workers_needed integer,
    pay_rate numeric,
    pay_unit text,
    job_status text,
    moderation_status text,
    moderation_notes text,
    moderated_at timestamptz,
    applicant_count bigint,
    accepted_count bigint,
    created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    cleaned_filter text := coalesce(NULLIF(btrim(status_filter), ''), 'all');
    safe_limit integer := GREATEST(1, LEAST(coalesce(page_limit, 200), 500));
    safe_offset integer := GREATEST(0, coalesce(page_offset, 0));
BEGIN
    IF NOT public.is_active_padaro_web_or_system_admin() THEN
        RAISE EXCEPTION 'Moderator or administrator access required' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        j.job_id,
        j.poster_id,
        poster.full_name AS poster_name,
        poster.email AS poster_email,
        j.title,
        j.description,
        j.task_type,
        j.crop_type,
        j.location_text,
        j.work_start_date,
        j.work_end_date,
        j.workers_needed,
        j.pay_rate,
        j.pay_unit,
        j.job_status,
        j.moderation_status,
        j.moderation_notes,
        j.moderated_at,
        count(app.application_id) FILTER (WHERE app.application_status <> 'withdrawn') AS applicant_count,
        count(app.application_id) FILTER (WHERE app.application_status = 'accepted') AS accepted_count,
        j.created_at
    FROM public.farm_jobs j
    JOIN public.user_accounts poster ON poster.user_id = j.poster_id
    LEFT JOIN public.farm_job_applications app ON app.job_id = j.job_id
    WHERE cleaned_filter = 'all'
       OR (cleaned_filter IN ('approved', 'flagged', 'removed') AND j.moderation_status = cleaned_filter)
       OR (cleaned_filter IN ('open', 'filled', 'closed', 'cancelled') AND j.job_status = cleaned_filter)
    GROUP BY j.job_id, poster.full_name, poster.email
    ORDER BY j.created_at DESC, j.job_id DESC
    LIMIT safe_limit
    OFFSET safe_offset;
END;
$$;

REVOKE ALL ON FUNCTION public.staff_list_farm_jobs(text, integer, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.staff_list_farm_jobs(text, integer, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.staff_moderate_farm_job(
    target_job_id bigint,
    next_moderation_status text,
    notes text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    staff_id bigint;
    cleaned_notes text := NULLIF(btrim(coalesce(notes, '')), '');
    updated_count integer;
BEGIN
    IF NOT public.is_active_padaro_web_or_system_admin() THEN
        RAISE EXCEPTION 'Moderator or administrator access required' USING ERRCODE = '42501';
    END IF;

    IF next_moderation_status NOT IN ('approved', 'flagged', 'removed') THEN
        RAISE EXCEPTION 'Invalid moderation status' USING ERRCODE = '22023';
    END IF;

    IF cleaned_notes IS NOT NULL AND char_length(cleaned_notes) > 500 THEN
        RAISE EXCEPTION 'Moderation notes must be 500 characters or fewer' USING ERRCODE = '22023';
    END IF;

    SELECT ua.user_id INTO staff_id
    FROM public.user_accounts ua
    WHERE ua.auth_user_id = (SELECT auth.uid())
      AND ua.account_status = 'active';

    UPDATE public.farm_jobs
    SET moderation_status = next_moderation_status,
        moderation_notes = cleaned_notes,
        moderated_by = staff_id,
        moderated_at = CURRENT_TIMESTAMP,
        updated_at = CURRENT_TIMESTAMP
    WHERE job_id = target_job_id;

    GET DIAGNOSTICS updated_count = ROW_COUNT;
    IF updated_count = 0 THEN
        RAISE EXCEPTION 'Farm job not found' USING ERRCODE = 'P0002';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.staff_moderate_farm_job(bigint, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.staff_moderate_farm_job(bigint, text, text) TO authenticated;

-- =============================================================================
-- 5. Notification Triggers
-- =============================================================================

CREATE OR REPLACE FUNCTION public.notify_on_farm_job_application_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    v_job_title text;
    v_poster_id bigint;
    v_applicant_name text;
    v_poster_name text;
BEGIN
    SELECT j.title, j.poster_id, poster.full_name
    INTO v_job_title, v_poster_id, v_poster_name
    FROM public.farm_jobs j
    JOIN public.user_accounts poster ON poster.user_id = j.poster_id
    WHERE j.job_id = NEW.job_id;

    SELECT ua.full_name INTO v_applicant_name
    FROM public.user_accounts ua
    WHERE ua.user_id = NEW.applicant_id;

    v_applicant_name := coalesce(v_applicant_name, 'A farmer');
    v_poster_name := coalesce(v_poster_name, 'Farm owner');

    IF TG_OP = 'INSERT' OR (TG_OP = 'UPDATE' AND OLD.application_status = 'withdrawn' AND NEW.application_status = 'pending') THEN
        PERFORM public.enqueue_notification(
            v_poster_id,
            'user',
            'farm_job',
            'New applicant for ' || v_job_title,
            v_applicant_name || ' applied to your farm job posting.',
            NULL,
            'open_jobs',
            jsonb_build_object(
                'job_id', NEW.job_id,
                'application_id', NEW.application_id,
                'tab', 'my_posts'
            ),
            NEW.applicant_id
        );
    ELSIF TG_OP = 'UPDATE' AND OLD.application_status = 'pending' AND NEW.application_status IN ('accepted', 'declined') THEN
        PERFORM public.enqueue_notification(
            NEW.applicant_id,
            'user',
            'farm_job',
            CASE NEW.application_status
                WHEN 'accepted' THEN 'Application accepted · ' || v_job_title
                ELSE 'Application update · ' || v_job_title
            END,
            CASE NEW.application_status
                WHEN 'accepted' THEN v_poster_name || ' accepted your application. Open Jobs to message them.'
                ELSE v_poster_name || ' declined your application for ' || v_job_title || '.'
            END,
            NULL,
            'open_jobs',
            jsonb_build_object(
                'job_id', NEW.job_id,
                'application_id', NEW.application_id,
                'tab', 'applications'
            ),
            v_poster_id
        );
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notify_on_farm_job_application_change ON public.farm_job_applications;
CREATE TRIGGER trg_notify_on_farm_job_application_change
    AFTER INSERT OR UPDATE ON public.farm_job_applications
    FOR EACH ROW
    EXECUTE FUNCTION public.notify_on_farm_job_application_change();

CREATE OR REPLACE FUNCTION public.notify_on_farm_job_message()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    v_applicant_id bigint;
    v_poster_id bigint;
    v_job_id bigint;
    v_job_title text;
    v_sender_name text;
    v_recipient_id bigint;
BEGIN
    SELECT app.applicant_id, j.poster_id, j.job_id, j.title
    INTO v_applicant_id, v_poster_id, v_job_id, v_job_title
    FROM public.farm_job_applications app
    JOIN public.farm_jobs j ON j.job_id = app.job_id
    WHERE app.application_id = NEW.application_id;

    IF v_poster_id IS NULL THEN
        RETURN NEW;
    END IF;

    v_recipient_id := CASE
        WHEN NEW.sender_id = v_applicant_id THEN v_poster_id
        ELSE v_applicant_id
    END;

    IF v_recipient_id IS NULL OR v_recipient_id = NEW.sender_id THEN
        RETURN NEW;
    END IF;

    SELECT ua.full_name INTO v_sender_name
    FROM public.user_accounts ua
    WHERE ua.user_id = NEW.sender_id;

    v_sender_name := coalesce(v_sender_name, 'PaDaro user');

    PERFORM public.enqueue_notification(
        v_recipient_id,
        'user',
        'farm_job',
        'Job message from ' || v_sender_name || ' · ' || v_job_title,
        left(btrim(NEW.body), 180),
        NULL,
        'open_jobs',
        jsonb_build_object(
            'job_id', v_job_id,
            'application_id', NEW.application_id
        ),
        NEW.sender_id
    );

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notify_on_farm_job_message ON public.farm_job_messages;
CREATE TRIGGER trg_notify_on_farm_job_message
    AFTER INSERT ON public.farm_job_messages
    FOR EACH ROW
    EXECUTE FUNCTION public.notify_on_farm_job_message();

COMMIT;
