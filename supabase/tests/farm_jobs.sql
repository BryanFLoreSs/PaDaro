-- Verifies 20261223000000_farm_jobs_marketplace.sql.
-- Runs inside BEGIN ... ROLLBACK so nothing is persisted.

BEGIN;

DO $$
DECLARE
    v_admin_auth uuid := gen_random_uuid();
    v_poster_auth uuid := gen_random_uuid();
    v_farmer_auth uuid := gen_random_uuid();
    v_unverified_auth uuid := gen_random_uuid();
    v_bystander_auth uuid := gen_random_uuid();
    v_admin_id bigint;
    v_poster_id bigint;
    v_farmer_id bigint;
    v_unverified_id bigint;
    v_bystander_id bigint;
    v_job_id bigint;
    v_app_id bigint;
    v_msg_id bigint;
    v_status text;
    v_mod_status text;
    v_count bigint;
BEGIN
    INSERT INTO auth.users (id, email, email_confirmed_at) VALUES
        (v_admin_auth, 'fj_admin@padaro.local', now()),
        (v_poster_auth, 'fj_poster@padaro.local', now()),
        (v_farmer_auth, 'fj_farmer@padaro.local', now()),
        (v_unverified_auth, 'fj_unverified@padaro.local', now()),
        (v_bystander_auth, 'fj_bystander@padaro.local', now());

    INSERT INTO public.user_accounts (auth_user_id, full_name, email, account_role, account_status, verification_status)
    VALUES (v_admin_auth, 'FJ Admin', 'fj_admin@padaro.local', 'administrator', 'active', 'verified')
    RETURNING user_id INTO v_admin_id;
    INSERT INTO public.user_accounts (auth_user_id, full_name, email, account_role, account_status, verification_status)
    VALUES (v_poster_auth, 'FJ Poster', 'fj_poster@padaro.local', 'resident', 'active', 'verified')
    RETURNING user_id INTO v_poster_id;
    INSERT INTO public.user_accounts (auth_user_id, full_name, email, account_role, account_status, verification_status)
    VALUES (v_farmer_auth, 'FJ Farmer', 'fj_farmer@padaro.local', 'resident', 'active', 'verified')
    RETURNING user_id INTO v_farmer_id;
    INSERT INTO public.user_accounts (auth_user_id, full_name, email, account_role, account_status, verification_status)
    VALUES (v_unverified_auth, 'FJ Unverified', 'fj_unverified@padaro.local', 'resident', 'active', 'pending')
    RETURNING user_id INTO v_unverified_id;
    INSERT INTO public.user_accounts (auth_user_id, full_name, email, account_role, account_status, verification_status)
    VALUES (v_bystander_auth, 'FJ Bystander', 'fj_bystander@padaro.local', 'resident', 'active', 'verified')
    RETURNING user_id INTO v_bystander_id;

    -- 1. Verified poster creates a farm job with equipment_operator task type.
    PERFORM set_config('request.jwt.claim.sub', v_poster_auth::text, true);
    EXECUTE 'SET LOCAL ROLE authenticated';

    v_job_id := public.create_farm_job(
        'Tractor operator for 3ha corn',
        'Need experienced operator for plowing',
        'equipment_operator',
        'Corn',
        'Brgy. Mailag, Valencia City',
        current_date + 1,
        current_date + 3,
        1,
        900.00,
        'day',
        7.9312,
        125.0985
    );

    -- 2. Unverified resident can browse jobs, but cannot post or apply.
    PERFORM set_config('request.jwt.claim.sub', v_unverified_auth::text, true);
    SELECT count(*) INTO v_count FROM public.browse_farm_jobs('', 'equipment_operator', NULL, NULL) WHERE job_id = v_job_id;
    IF v_count <> 1 THEN
        RAISE EXCEPTION 'Unverified resident should be able to browse open farm jobs';
    END IF;

    BEGIN
        PERFORM public.create_farm_job('Blocked', 'Desc', 'harvesting', NULL, 'Loc', current_date, current_date, 1, 500, 'day');
        RAISE EXCEPTION 'Unverified resident must not be able to post jobs';
    EXCEPTION WHEN SQLSTATE '42501' THEN NULL;
    END;

    BEGIN
        PERFORM public.apply_to_farm_job(v_job_id, 'I can help');
        RAISE EXCEPTION 'Unverified resident must not be able to apply';
    EXCEPTION WHEN SQLSTATE '42501' THEN NULL;
    END;

    -- 3. Verified farmer applies to the job; poster accepts -> job auto-fills.
    PERFORM set_config('request.jwt.claim.sub', v_farmer_auth::text, true);
    v_app_id := public.apply_to_farm_job(v_job_id, '5 years tractor experience');

    PERFORM set_config('request.jwt.claim.sub', v_poster_auth::text, true);
    PERFORM public.decide_farm_job_application(v_app_id, 'accepted');

    SELECT job_status INTO v_status FROM public.list_my_posted_farm_jobs() WHERE job_id = v_job_id;
    IF v_status <> 'filled' THEN
        RAISE EXCEPTION 'Expected job_status=filled after filling all 1 worker slots, got %', v_status;
    END IF;

    -- 4. Bystander cannot apply to a filled job or read/send participant chat.
    PERFORM set_config('request.jwt.claim.sub', v_bystander_auth::text, true);
    BEGIN
        PERFORM public.apply_to_farm_job(v_job_id, 'Late');
        RAISE EXCEPTION 'Should not allow applying to a filled job';
    EXCEPTION WHEN SQLSTATE '22023' THEN NULL;
    END;

    BEGIN
        PERFORM * FROM public.list_farm_job_messages(v_app_id);
        RAISE EXCEPTION 'Non-participant must not read job chat';
    EXCEPTION WHEN SQLSTATE '42501' THEN NULL;
    END;

    -- 5. Participant chat works for farmer and poster.
    PERFORM set_config('request.jwt.claim.sub', v_farmer_auth::text, true);
    v_msg_id := public.send_farm_job_message(v_app_id, 'What time should I arrive?');
    IF v_msg_id IS NULL THEN
        RAISE EXCEPTION 'Message insert failed';
    END IF;

    PERFORM set_config('request.jwt.claim.sub', v_poster_auth::text, true);
    SELECT count(*) INTO v_count FROM public.list_farm_job_messages(v_app_id);
    IF v_count <> 1 THEN
        RAISE EXCEPTION 'Expected 1 chat message, got %', v_count;
    END IF;

    -- 6. Staff moderation works and non-staff cannot moderate.
    BEGIN
        PERFORM public.staff_moderate_farm_job(v_job_id, 'flagged', 'Test');
        RAISE EXCEPTION 'Resident must not be able to moderate farm jobs';
    EXCEPTION WHEN SQLSTATE '42501' THEN NULL;
    END;

    PERFORM set_config('request.jwt.claim.sub', v_admin_auth::text, true);
    PERFORM public.staff_moderate_farm_job(v_job_id, 'flagged', 'Needs clearer location');
    SELECT moderation_status INTO v_mod_status FROM public.staff_list_farm_jobs('flagged', 50, 0) WHERE job_id = v_job_id;
    IF v_mod_status <> 'flagged' THEN
        RAISE EXCEPTION 'Expected moderation_status=flagged, got %', v_mod_status;
    END IF;
END $$;

ROLLBACK;
