-- Durable storage cleanup queue for approved account deletions and deactivations.
-- When an administrator approves an account deletion request, any stored
-- resident ID document or profile avatar path is queued here for removal from
-- Supabase Storage by the cleanup-deleted-account-storage Edge Function.

BEGIN;

CREATE TABLE IF NOT EXISTS public.storage_cleanup_queue (
    cleanup_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    bucket_id text NOT NULL CHECK (bucket_id IN ('resident-ids', 'profile-avatars')),
    object_path text NOT NULL CHECK (length(btrim(object_path)) > 0),
    user_id bigint,
    request_id bigint,
    status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'deleted', 'failed')),
    attempts integer NOT NULL DEFAULT 0 CHECK (attempts >= 0),
    last_error text,
    created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    processed_at timestamptz
);

CREATE INDEX IF NOT EXISTS storage_cleanup_queue_pending_idx
    ON public.storage_cleanup_queue (status, created_at)
    WHERE status = 'pending';

ALTER TABLE public.storage_cleanup_queue ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.storage_cleanup_queue FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.storage_cleanup_queue TO service_role;
GRANT USAGE, SELECT ON SEQUENCE public.storage_cleanup_queue_cleanup_id_seq TO service_role;

CREATE OR REPLACE FUNCTION public.admin_resolve_account_deletion_request(
    p_request_id bigint,
    p_approve boolean,
    p_notes text DEFAULT NULL
)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
SET lock_timeout = '5s'
AS $$
DECLARE
    v_admin_id bigint;
    v_user_id bigint;
    v_auth_user_id uuid;
    v_id_document_path text;
    v_avatar_path text;
    v_status text;
    v_notes text := NULLIF(left(btrim(coalesce(p_notes, '')), 500), '');
    v_has_history boolean;
BEGIN
    IF NOT public.is_active_padaro_administrator() THEN
        RAISE EXCEPTION 'Administrator access required' USING ERRCODE = '42501';
    END IF;

    SELECT user_id INTO v_admin_id
    FROM public.user_accounts WHERE auth_user_id = auth.uid();

    SELECT r.user_id INTO v_user_id
    FROM public.account_deletion_requests r
    WHERE r.request_id = p_request_id AND r.status = 'pending'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Open deletion request not found' USING ERRCODE = 'P0002';
    END IF;

    IF NOT coalesce(p_approve, false) THEN
        v_status := 'declined';
    ELSE
        SELECT ua.auth_user_id, ua.id_document_path, ua.avatar_path
        INTO v_auth_user_id, v_id_document_path, v_avatar_path
        FROM public.user_accounts ua
        WHERE ua.user_id = v_user_id
        FOR UPDATE;

        IF EXISTS (
            SELECT 1
            FROM public.equipment_transactions et
            JOIN public.equipment_requests er ON er.request_id = et.request_id
            JOIN public.equipment_listings el ON el.listing_id = er.listing_id
            WHERE et.transaction_status = 'released'
              AND (er.requester_id = v_user_id OR el.owner_id = v_user_id)
        ) THEN
            RAISE EXCEPTION 'Cannot approve deletion while equipment is currently out on a booking'
                USING ERRCODE = '22023';
        END IF;

        v_has_history :=
            EXISTS (SELECT 1 FROM public.equipment_listings WHERE owner_id = v_user_id)
            OR EXISTS (SELECT 1 FROM public.equipment_requests WHERE requester_id = v_user_id)
            OR EXISTS (SELECT 1 FROM public.listing_reviews WHERE administrator_id = v_user_id);

        IF v_has_history THEN
            UPDATE public.user_accounts
            SET account_status = 'inactive',
                id_document_path = NULL,
                avatar_path = NULL
            WHERE user_id = v_user_id;
            v_status := 'deactivated';
        ELSE
            v_status := 'deleted';
        END IF;
    END IF;

    UPDATE public.account_deletion_requests
    SET status = v_status,
        admin_notes = v_notes,
        resolved_at = CURRENT_TIMESTAMP,
        resolved_by = v_admin_id
    WHERE request_id = p_request_id;

    IF v_status IN ('deleted', 'deactivated') THEN
        IF NULLIF(btrim(coalesce(v_id_document_path, '')), '') IS NOT NULL THEN
            INSERT INTO public.storage_cleanup_queue (bucket_id, object_path, user_id, request_id)
            VALUES ('resident-ids', btrim(v_id_document_path), v_user_id, p_request_id);
        END IF;

        IF NULLIF(btrim(coalesce(v_avatar_path, '')), '') IS NOT NULL THEN
            INSERT INTO public.storage_cleanup_queue (bucket_id, object_path, user_id, request_id)
            VALUES ('profile-avatars', btrim(v_avatar_path), v_user_id, p_request_id);
        END IF;
    END IF;

    IF v_status = 'deleted' THEN
        DELETE FROM public.user_accounts WHERE user_id = v_user_id;
        IF v_auth_user_id IS NOT NULL THEN
            DELETE FROM auth.users WHERE id = v_auth_user_id;
        END IF;
    ELSIF v_status = 'declined' THEN
        PERFORM public.enqueue_notification(
            v_user_id,
            'user',
            'system',
            'Account deletion request declined',
            coalesce(v_notes, 'Contact PaDaro support for details.'),
            NULL,
            'open_profile',
            jsonb_build_object('request_id', p_request_id),
            v_admin_id
        );
    END IF;

    RETURN v_status;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_resolve_account_deletion_request(bigint, boolean, text)
    FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_resolve_account_deletion_request(bigint, boolean, text)
    TO authenticated;

COMMIT;
