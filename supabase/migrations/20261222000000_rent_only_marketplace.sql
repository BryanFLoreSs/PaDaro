-- Convert PaDaro to a rent-only marketplace:
-- 1. Remove the Level 2 (150 EXP) gate for publishing paid rental listings.
-- 2. Enforce offer_type = 'rent' with a positive daily_rate in create_equipment_listing.
-- 3. Restrict search_equipment_listings and request_equipment_listing to 'rent' mode.
-- 4. Update get_my_wallet_summary so can_publish_paid_rentals is always true,
--    and update get_my_wallet_activity label for 'first_borrow' (preserving the key).
-- 5. Enforce rent-only constraints on new/updated equipment_listings and equipment_requests.

BEGIN;

-- 1. Drop the Level 2 paid-rental trigger and function.
DROP TRIGGER IF EXISTS enforce_level2_for_paid_rentals ON public.equipment_listings;
DROP FUNCTION IF EXISTS public.enforce_level2_for_paid_rentals();

-- 2. Update create_equipment_listing (preserving exact 9-arg signature and grants).
DROP FUNCTION IF EXISTS public.create_equipment_listing(text, text, text, numeric, bigint, text, numeric, double precision, double precision);
CREATE FUNCTION public.create_equipment_listing(
    equipment_name text,
    equipment_description text,
    offer text,
    daily_rate numeric,
    target_category_id bigint DEFAULT NULL,
    target_pickup_location text DEFAULT NULL,
    target_deposit_amount numeric DEFAULT 100.00,
    target_pickup_lat double precision DEFAULT NULL,
    target_pickup_lng double precision DEFAULT NULL
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.active_resident_id();
    result bigint;
    cleaned_location text := NULLIF(btrim(coalesce(target_pickup_location, '')), '');
    resolved_deposit numeric(10, 2) := round(coalesce(target_deposit_amount, 100.00), 2);
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'Active resident required' USING ERRCODE = '42501';
    END IF;

    IF offer IS DISTINCT FROM 'rent' THEN
        RAISE EXCEPTION 'PaDaro listings are rent-only'
            USING ERRCODE = '22023';
    END IF;

    IF daily_rate IS NULL OR daily_rate <= 0 OR daily_rate = 'NaN'::numeric THEN
        RAISE EXCEPTION 'Daily rental rate must be greater than zero'
            USING ERRCODE = '22023';
    END IF;

    IF resolved_deposit < 100.00 THEN
        RAISE EXCEPTION 'Refundable deposit must be at least ₱100 for PayMongo GCash'
            USING ERRCODE = '22023';
    END IF;

    IF (target_pickup_lat IS NULL) <> (target_pickup_lng IS NULL) THEN
        RAISE EXCEPTION 'Pickup latitude and longitude must both be provided'
            USING ERRCODE = '22023';
    END IF;

    IF target_pickup_lat IS NOT NULL AND NOT (target_pickup_lat >= -90 AND target_pickup_lat <= 90) THEN
        RAISE EXCEPTION 'Pickup latitude must be between -90 and 90'
            USING ERRCODE = '22023';
    END IF;

    IF target_pickup_lng IS NOT NULL AND NOT (target_pickup_lng >= -180 AND target_pickup_lng <= 180) THEN
        RAISE EXCEPTION 'Pickup longitude must be between -180 and 180'
            USING ERRCODE = '22023';
    END IF;

    INSERT INTO public.equipment_listings (
        owner_id,
        category_id,
        item_name,
        description,
        offer_type,
        rental_rate,
        rate_unit,
        pickup_location,
        deposit_amount,
        pickup_lat,
        pickup_lng
    )
    VALUES (
        resident,
        target_category_id,
        btrim(equipment_name),
        btrim(equipment_description),
        'rent',
        round(daily_rate, 2),
        'day',
        cleaned_location,
        resolved_deposit,
        target_pickup_lat,
        target_pickup_lng
    )
    RETURNING listing_id INTO result;

    PERFORM public.award_resident_xp_and_points(
        resident, 100, 10, 'first_listing', 'first_listing:' || resident::text
    );
    PERFORM public.award_resident_xp_and_points(
        resident, 20, 2, 'listing_bonus', 'listing_created:' || result::text
    );

    RETURN result;
END;
$$;

REVOKE ALL ON FUNCTION public.create_equipment_listing(text, text, text, numeric, bigint, text, numeric, double precision, double precision) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_equipment_listing(text, text, text, numeric, bigint, text, numeric, double precision, double precision) TO authenticated;

-- 3. Update search_equipment_listings (preserving exact 5-arg signature and grants).
DROP FUNCTION IF EXISTS public.search_equipment_listings(text, date, date, text, bigint);
CREATE FUNCTION public.search_equipment_listings(
    search_text text,
    start_on date,
    end_on date,
    mode text,
    target_category_id bigint DEFAULT NULL
)
RETURNS TABLE (
    listing_id bigint,
    item_name text,
    description text,
    rental_rate numeric,
    rate_unit text,
    category_id bigint,
    category_name text,
    pickup_location text,
    deposit_amount numeric,
    pickup_lat double precision,
    pickup_lng double precision
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
    SELECT
        listing.listing_id,
        listing.item_name,
        listing.description,
        listing.rental_rate,
        listing.rate_unit,
        category.category_id,
        category.category_name,
        listing.pickup_location,
        listing.deposit_amount,
        listing.pickup_lat,
        listing.pickup_lng
    FROM public.equipment_listings AS listing
    LEFT JOIN public.equipment_categories AS category
        ON category.category_id = listing.category_id
       AND category.category_status = 'active'
    WHERE start_on IS NOT NULL
      AND end_on IS NOT NULL
      AND start_on <= end_on
      AND isfinite(start_on)
      AND isfinite(end_on)
      AND coalesce(mode, 'rent') = 'rent'
      AND listing.owner_id <> public.signed_in_active_resident_id()
      AND listing.listing_status = 'active'
      AND listing.offer_type = 'rent'
      AND public.borrow_listing_is_reviewed(listing.listing_id)
      AND (target_category_id IS NULL OR category.category_id = target_category_id)
      AND strpos(
          lower(
              listing.item_name || ' ' || listing.description || ' ' ||
              coalesce(listing.pickup_location, '')
          ),
          lower(coalesce(btrim(search_text), ''))
      ) > 0
      AND NOT EXISTS (
          SELECT 1
          FROM public.equipment_calendar AS calendar
          WHERE calendar.listing_id = listing.listing_id
            AND calendar.occupied_dates && CASE
                WHEN start_on <= end_on THEN daterange(start_on, end_on, '[]')
            END
      )
    ORDER BY listing.item_name, listing.listing_id
    LIMIT 50
$$;

REVOKE ALL ON FUNCTION public.search_equipment_listings(text, date, date, text, bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.search_equipment_listings(text, date, date, text, bigint) TO authenticated;

-- 4. Update request_equipment_listing (preserving exact 4-arg signature and grants).
CREATE OR REPLACE FUNCTION public.request_equipment_listing(
    target_listing bigint,
    start_on date,
    end_on date,
    mode text
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    resident bigint := public.active_resident_id();
    request bigint;
BEGIN
    IF resident IS NULL THEN
        RAISE EXCEPTION 'An active resident profile is required' USING ERRCODE = '42501';
    END IF;
    IF mode IS DISTINCT FROM 'rent' THEN
        RAISE EXCEPTION 'PaDaro bookings are rent-only' USING ERRCODE = '22023';
    END IF;
    IF start_on IS NULL OR end_on IS NULL OR NOT isfinite(start_on) OR NOT isfinite(end_on) OR start_on > end_on THEN
        RAISE EXCEPTION 'Choose a valid date range' USING ERRCODE = '22023';
    END IF;

    PERFORM 1 FROM public.equipment_listings
    WHERE listing_id = target_listing AND owner_id <> resident
      AND listing_status = 'active' AND offer_type = 'rent'
    FOR SHARE;
    IF NOT FOUND OR NOT public.borrow_listing_is_reviewed(target_listing) THEN
        RAISE EXCEPTION 'This listing is no longer available' USING ERRCODE = 'P0001';
    END IF;

    PERFORM pg_advisory_xact_lock(hashtextextended('padaro.equipment_calendar:' || target_listing::text, 0));

    SELECT request_id INTO request FROM public.equipment_requests
    WHERE listing_id = target_listing AND requester_id = resident AND request_type = 'rent'
      AND requested_start_date = start_on AND requested_end_date = end_on AND request_status = 'pending'
    ORDER BY request_id LIMIT 1;
    IF FOUND THEN RETURN request; END IF;

    IF EXISTS (
        SELECT 1 FROM public.equipment_calendar WHERE listing_id = target_listing
          AND occupied_dates && daterange(start_on, end_on, '[]')
    ) THEN
        RAISE EXCEPTION 'This item is unavailable on those dates' USING ERRCODE = 'P0001';
    END IF;

    INSERT INTO public.equipment_requests (
        listing_id, requester_id, request_type, requested_start_date, requested_end_date
    ) VALUES (target_listing, resident, 'rent', start_on, end_on)
    RETURNING request_id INTO request;

    PERFORM public.award_resident_xp_and_points(
        resident, 100, 5, 'first_borrow', 'first_borrow:' || resident::text, request
    );

    RETURN request;
END;
$$;

REVOKE ALL ON FUNCTION public.request_equipment_listing(bigint, date, date, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_equipment_listing(bigint, date, date, text) TO authenticated;

-- 5. Update get_my_wallet_summary (can_publish_paid_rentals is always true).
CREATE OR REPLACE FUNCTION public.get_my_wallet_summary()
RETURNS TABLE (
    user_id bigint,
    xp integer,
    trust_points integer,
    balance_php numeric,
    level integer,
    level_title text,
    discount_percent smallint,
    floor_xp integer,
    next_level_xp integer,
    can_publish_paid_rentals boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    resident bigint;
    w public.resident_wallets%ROWTYPE;
BEGIN
    SELECT ua.user_id INTO resident
    FROM public.user_accounts AS ua
    WHERE ua.auth_user_id = (SELECT auth.uid())
      AND ua.account_role = 'resident'
      AND ua.account_status = 'active'
    LIMIT 1;

    IF resident IS NULL THEN
        RETURN;
    END IF;

    PERFORM public.ensure_resident_wallet(resident);
    SELECT * INTO STRICT w FROM public.resident_wallets WHERE resident_wallets.user_id = resident;

    RETURN QUERY
    SELECT
        w.user_id,
        w.xp,
        w.trust_points,
        w.balance_php,
        lvl.level,
        lvl.level_title,
        lvl.discount_percent,
        lvl.floor_xp,
        lvl.next_level_xp,
        true
    FROM public.padaro_level_for_xp(w.xp) AS lvl;
END;
$$;

REVOKE ALL ON FUNCTION public.get_my_wallet_summary() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_wallet_summary() TO authenticated;

-- Update user-facing label for 'first_borrow' while keeping the internal reason key intact.
CREATE OR REPLACE FUNCTION public.get_my_wallet_activity(p_limit integer DEFAULT 30)
RETURNS TABLE (
    kind text,
    amount_label text,
    description text,
    created_at timestamptz,
    request_id bigint
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    resident bigint;
    bounded_limit integer := greatest(1, least(coalesce(p_limit, 30), 100));
BEGIN
    SELECT ua.user_id INTO resident
    FROM public.user_accounts AS ua
    WHERE ua.auth_user_id = (SELECT auth.uid())
      AND ua.account_role = 'resident'
      AND ua.account_status = 'active'
    LIMIT 1;

    IF resident IS NULL THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT
        combined.kind,
        combined.amount_label,
        combined.description,
        combined.created_at,
        combined.request_id
    FROM (
        SELECT
            'wallet'::text AS kind,
            CASE
                WHEN wt.amount_php >= 0 THEN '+₱' || to_char(wt.amount_php, 'FM999999990.00')
                ELSE '-₱' || to_char(abs(wt.amount_php), 'FM999999990.00')
            END AS amount_label,
            wt.description,
            wt.created_at,
            wt.request_id
        FROM public.wallet_transactions AS wt
        WHERE wt.user_id = resident

        UNION ALL

        SELECT
            'points'::text AS kind,
            CASE
                WHEN pt.points_delta >= 0 THEN '+' || pt.points_delta::text || ' pts'
                ELSE pt.points_delta::text || ' pts'
            END AS amount_label,
            CASE pt.reason
                WHEN 'id_verified' THEN 'ID verified (+50 EXP & Trust Points)'
                WHEN 'first_listing' THEN 'First listing milestone (+100 EXP & Trust Points)'
                WHEN 'listing_bonus' THEN 'Published a listing (+20 EXP & Trust Points)'
                WHEN 'first_borrow' THEN 'First rental request milestone (+100 EXP & Trust Points)'
                WHEN 'on_time_return_milestone' THEN 'First on-time return milestone (+150 EXP & Trust Points)'
                WHEN 'on_time_return' THEN 'On-time return (+40 EXP & Trust Points)'
                WHEN 'completed_lend' THEN 'Completed rental (+25 EXP & Trust Points)'
                WHEN 'deposit_spent' THEN 'Non-refundable deposit paid with Trust Points'
                ELSE pt.reason
            END AS description,
            pt.created_at,
            pt.request_id
        FROM public.trust_point_transactions AS pt
        WHERE pt.user_id = resident
    ) AS combined
    ORDER BY combined.created_at DESC
    LIMIT bounded_limit;
END;
$$;

REVOKE ALL ON FUNCTION public.get_my_wallet_activity(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_wallet_activity(integer) TO authenticated;

-- 6. Enforce rent-only constraints on new/updated listings and requests.
ALTER TABLE public.equipment_listings
    DROP CONSTRAINT IF EXISTS equipment_listings_rent_only,
    ADD CONSTRAINT equipment_listings_rent_only CHECK (
        offer_type = 'rent'
        AND rental_rate IS NOT NULL
        AND rental_rate > 0
        AND rental_rate <> 'NaN'::numeric
        AND rate_unit IS NOT NULL
        AND btrim(rate_unit) <> ''
    ) NOT VALID;

ALTER TABLE public.equipment_requests
    DROP CONSTRAINT IF EXISTS equipment_requests_rent_only,
    ADD CONSTRAINT equipment_requests_rent_only CHECK (
        request_type = 'rent'
    ) NOT VALID;

COMMIT;
