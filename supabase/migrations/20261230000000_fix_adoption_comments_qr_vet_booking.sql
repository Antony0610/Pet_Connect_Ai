-- ============================================================================
-- PetConnect AI: Phase 1 — Ownership RLS, Broken Trigger Cleanup,
-- Adoption Tracker & Handoff, Community Comment Moderation (Edit/Hide),
-- Emergency QR Phone Privacy, Hardened Public RPCs, Bookable Vets RPC
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

-- 1. Close bulk PII exposure on vw_public_emergency_pet (if present)
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_views
        WHERE schemaname = 'public' AND viewname = 'vw_public_emergency_pet'
    ) THEN
        EXECUTE 'REVOKE ALL ON public.vw_public_emergency_pet FROM PUBLIC, anon, authenticated';
    END IF;
END $$;

-- 2. Harden public.profiles privilege protection (INSERT + UPDATE)
CREATE OR REPLACE FUNCTION public.protect_profile_privileged_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    is_service_role boolean := current_setting('role', true) = 'service_role';
    caller_is_admin boolean := false;
BEGIN
    IF is_service_role OR auth.uid() IS NULL THEN
        RETURN NEW;
    END IF;

    SELECT EXISTS (
        SELECT 1 FROM public.profiles
        WHERE id = auth.uid() AND role = 'administrator'
    ) INTO caller_is_admin;

    IF TG_OP = 'INSERT' THEN
        IF NOT caller_is_admin THEN
            IF NEW.role = 'administrator' THEN
                NEW.role := 'pet_owner';
            END IF;
            NEW.is_suspended := false;
        END IF;
        RETURN NEW;
    END IF;

    IF TG_OP = 'UPDATE' AND NOT caller_is_admin THEN
        IF NEW.role IS DISTINCT FROM OLD.role THEN
            RAISE EXCEPTION 'Unauthorized: Only administrators may modify account roles.';
        END IF;
        IF NEW.is_suspended IS DISTINCT FROM OLD.is_suspended THEN
            RAISE EXCEPTION 'Unauthorized: Only administrators may modify account suspension status.';
        END IF;
        IF NEW.id IS DISTINCT FROM OLD.id THEN
            RAISE EXCEPTION 'Profile ID is immutable.';
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS enforce_profile_role_protection ON public.profiles;
DROP TRIGGER IF EXISTS trg_protect_profile_privileged_columns ON public.profiles;
CREATE TRIGGER trg_protect_profile_privileged_columns
    BEFORE INSERT OR UPDATE ON public.profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_profile_privileged_columns();

-- 3. Lock down adoption_listings RLS (replaces 4 wide-open public policies)
ALTER TABLE public.adoption_listings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.adoption_listings
    ALTER COLUMN owner_id SET DEFAULT auth.uid();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.adoption_listings WHERE owner_id IS NULL
    ) THEN
        ALTER TABLE public.adoption_listings ALTER COLUMN owner_id SET NOT NULL;
    END IF;
END $$;

DROP POLICY IF EXISTS "Allow public select adoption listings" ON public.adoption_listings;
DROP POLICY IF EXISTS "Allow public insert adoption listings" ON public.adoption_listings;
DROP POLICY IF EXISTS "Allow public update adoption listings" ON public.adoption_listings;
DROP POLICY IF EXISTS "Allow public delete adoption listings" ON public.adoption_listings;
DROP POLICY IF EXISTS "adoption_listings_select_active_or_owner" ON public.adoption_listings;
DROP POLICY IF EXISTS "adoption_listings_insert_owner" ON public.adoption_listings;
DROP POLICY IF EXISTS "adoption_listings_update_owner_or_admin" ON public.adoption_listings;
DROP POLICY IF EXISTS "adoption_listings_delete_owner_or_admin" ON public.adoption_listings;

CREATE POLICY "adoption_listings_select_active_or_owner"
    ON public.adoption_listings
    FOR SELECT
    TO anon, authenticated
    USING (
        lower(status) = 'active'
        OR owner_id = (SELECT auth.uid())
        OR public.is_admin()
    );

CREATE POLICY "adoption_listings_insert_owner"
    ON public.adoption_listings
    FOR INSERT
    TO authenticated
    WITH CHECK (owner_id = (SELECT auth.uid()));

CREATE POLICY "adoption_listings_update_owner_or_admin"
    ON public.adoption_listings
    FOR UPDATE
    TO authenticated
    USING (owner_id = (SELECT auth.uid()) OR public.is_admin())
    WITH CHECK (owner_id = (SELECT auth.uid()) OR public.is_admin());

CREATE POLICY "adoption_listings_delete_owner_or_admin"
    ON public.adoption_listings
    FOR DELETE
    TO authenticated
    USING (owner_id = (SELECT auth.uid()) OR public.is_admin());

-- 4. Fix adoption_inquiries: drop broken legacy trigger referencing nonexistent
--    user_id / notes columns (which crashed EVERY web & app inquiry insert!),
--    add tracking_code + updated_at, tighten RLS, and expose safe public RPCs.
DROP TRIGGER IF EXISTS on_adoption_inquiry_created ON public.adoption_inquiries;
DROP FUNCTION IF EXISTS public.notify_adoption_inquiry();

ALTER TABLE public.adoption_inquiries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.adoption_inquiries
    ADD COLUMN IF NOT EXISTS tracking_code text,
    ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

CREATE UNIQUE INDEX IF NOT EXISTS idx_adoption_inquiries_tracking_code
    ON public.adoption_inquiries (tracking_code)
    WHERE tracking_code IS NOT NULL;

ALTER TABLE public.adoption_inquiries
    DROP CONSTRAINT IF EXISTS chk_adoption_inquiries_status;
ALTER TABLE public.adoption_inquiries
    ADD CONSTRAINT chk_adoption_inquiries_status
    CHECK (
        lower(status) = ANY (ARRAY[
            'pending', 'under_review', 'reviewing', 'approved',
            'meet_and_greet', 'rejected', 'declined', 'adopted', 'withdrawn'
        ])
    );

CREATE OR REPLACE FUNCTION public.generate_adoption_tracking_code()
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = 'public', 'extensions'
AS $function$
DECLARE
    alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    raw_bytes bytea;
    code text;
    i integer;
BEGIN
    LOOP
        raw_bytes := extensions.gen_random_bytes(6);
        code := 'PC-';
        FOR i IN 0..5 LOOP
            code := code || substr(alphabet, (get_byte(raw_bytes, i) % length(alphabet)) + 1, 1);
        END LOOP;
        EXIT WHEN NOT EXISTS (
            SELECT 1 FROM public.adoption_inquiries WHERE tracking_code = code
        );
    END LOOP;
    RETURN code;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_adoption_inquiry_defaults()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.tracking_code IS NULL OR btrim(NEW.tracking_code) = '' THEN
            NEW.tracking_code := public.generate_adoption_tracking_code();
        ELSE
            NEW.tracking_code := upper(btrim(NEW.tracking_code));
        END IF;
        NEW.status := lower(COALESCE(NULLIF(btrim(NEW.status), ''), 'pending'));
        NEW.updated_at := now();
    ELSIF TG_OP = 'UPDATE' THEN
        NEW.status := lower(COALESCE(NULLIF(btrim(NEW.status), ''), OLD.status));
        NEW.tracking_code := OLD.tracking_code;
        NEW.updated_at := now();
    END IF;
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_adoption_inquiry_defaults ON public.adoption_inquiries;
CREATE TRIGGER trg_adoption_inquiry_defaults
    BEFORE INSERT OR UPDATE ON public.adoption_inquiries
    FOR EACH ROW
    EXECUTE FUNCTION public.set_adoption_inquiry_defaults();

-- Backfill any existing rows (0 live right now, safe for any environment)
UPDATE public.adoption_inquiries
SET tracking_code = public.generate_adoption_tracking_code()
WHERE tracking_code IS NULL OR btrim(tracking_code) = '';

CREATE OR REPLACE FUNCTION public.notify_owner_on_adoption_inquiry()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    target_owner_id uuid;
    target_pet_name text;
BEGIN
    SELECT al.owner_id, al.name
      INTO target_owner_id, target_pet_name
    FROM public.adoption_listings al
    WHERE al.id = NEW.listing_id;

    -- Skip self-notification when an owner tests their own listing while logged in
    IF target_owner_id IS NOT NULL AND (auth.uid() IS NULL OR auth.uid() <> target_owner_id) THEN
        INSERT INTO public.user_notifications (
            id,
            user_id,
            title,
            body,
            notification_type,
            payload,
            is_read,
            created_at
        ) VALUES (
            gen_random_uuid(),
            target_owner_id,
            'New Adoption Inquiry for ' || COALESCE(target_pet_name, 'Pet'),
            COALESCE(NEW.applicant_name, 'An applicant')
                || ' (' || COALESCE(NEW.applicant_phone, 'No phone') || ')'
                || ' submitted an inquiry to adopt ' || COALESCE(target_pet_name, 'your pet') || '.',
            'ADOPTION',
            jsonb_build_object(
                'event_type', 'adoption_inquiry',
                'listing_id', NEW.listing_id,
                'inquiry_id', NEW.id,
                'tracking_code', NEW.tracking_code,
                'applicant_name', NEW.applicant_name,
                'applicant_phone', NEW.applicant_phone,
                'applicant_email', NEW.applicant_email,
                'living_arrangement', COALESCE(NEW.living_arrangement, NEW.housing_type),
                'pet_experience', NEW.pet_experience,
                'message', NEW.message
            ),
            false,
            now()
        );
    END IF;
    RETURN NEW;
END;
$function$;

DROP POLICY IF EXISTS "Listing owners can view received inquiries" ON public.adoption_inquiries;
DROP POLICY IF EXISTS "Public can submit adoption inquiries" ON public.adoption_inquiries;
DROP POLICY IF EXISTS "Anon insert adoption_inquiries" ON public.adoption_inquiries;
DROP POLICY IF EXISTS "Owner read own listing inquiries" ON public.adoption_inquiries;
DROP POLICY IF EXISTS "adoption_inquiries_insert_public" ON public.adoption_inquiries;
DROP POLICY IF EXISTS "adoption_inquiries_select_owner_or_admin" ON public.adoption_inquiries;
DROP POLICY IF EXISTS "adoption_inquiries_update_owner_or_admin" ON public.adoption_inquiries;
DROP POLICY IF EXISTS "adoption_inquiries_delete_owner_or_admin" ON public.adoption_inquiries;

CREATE POLICY "adoption_inquiries_insert_public"
    ON public.adoption_inquiries
    FOR INSERT
    TO anon, authenticated
    WITH CHECK (
        lower(status) = 'pending'
        AND EXISTS (
            SELECT 1 FROM public.adoption_listings al
            WHERE al.id = adoption_inquiries.listing_id
              AND lower(al.status) = 'active'
        )
    );

CREATE POLICY "adoption_inquiries_select_owner_or_admin"
    ON public.adoption_inquiries
    FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.adoption_listings al
            WHERE al.id = adoption_inquiries.listing_id
              AND al.owner_id = (SELECT auth.uid())
        )
        OR public.is_admin()
    );

CREATE POLICY "adoption_inquiries_update_owner_or_admin"
    ON public.adoption_inquiries
    FOR UPDATE
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.adoption_listings al
            WHERE al.id = adoption_inquiries.listing_id
              AND al.owner_id = (SELECT auth.uid())
        )
        OR public.is_admin()
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.adoption_listings al
            WHERE al.id = adoption_inquiries.listing_id
              AND al.owner_id = (SELECT auth.uid())
        )
        OR public.is_admin()
    );

CREATE POLICY "adoption_inquiries_delete_owner_or_admin"
    ON public.adoption_inquiries
    FOR DELETE
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.adoption_listings al
            WHERE al.id = adoption_inquiries.listing_id
              AND al.owner_id = (SELECT auth.uid())
        )
        OR public.is_admin()
    );

-- Safe public submission RPC returning tracking_code without exposing applicant PII
CREATE OR REPLACE FUNCTION public.submit_public_adoption_inquiry(
    p_listing_id uuid,
    p_applicant_name text,
    p_applicant_phone text,
    p_applicant_email text DEFAULT NULL,
    p_living_arrangement text DEFAULT NULL,
    p_pet_experience text DEFAULT NULL,
    p_message text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_pet_name text;
    v_tracking_code text;
    v_status text;
BEGIN
    IF p_listing_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Listing ID is required.');
    END IF;
    IF btrim(COALESCE(p_applicant_name, '')) = '' OR btrim(COALESCE(p_applicant_phone, '')) = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Name and phone number are required.');
    END IF;

    SELECT al.name INTO v_pet_name
    FROM public.adoption_listings al
    WHERE al.id = p_listing_id AND lower(al.status) = 'active';

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'This adoption listing is no longer active.');
    END IF;

    INSERT INTO public.adoption_inquiries (
        listing_id,
        applicant_name,
        applicant_phone,
        applicant_email,
        living_arrangement,
        housing_type,
        pet_experience,
        message,
        status
    ) VALUES (
        p_listing_id,
        btrim(p_applicant_name),
        btrim(p_applicant_phone),
        NULLIF(btrim(COALESCE(p_applicant_email, '')), ''),
        NULLIF(btrim(COALESCE(p_living_arrangement, '')), ''),
        NULLIF(btrim(COALESCE(p_living_arrangement, '')), ''),
        NULLIF(btrim(COALESCE(p_pet_experience, '')), ''),
        NULLIF(btrim(COALESCE(p_message, '')), ''),
        'pending'
    )
    RETURNING tracking_code, status INTO v_tracking_code, v_status;

    RETURN jsonb_build_object(
        'success', true,
        'tracking_code', v_tracking_code,
        'pet_name', v_pet_name,
        'status', v_status
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.submit_public_adoption_inquiry(uuid, text, text, text, text, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.submit_public_adoption_inquiry(uuid, text, text, text, text, text, text) TO anon, authenticated;

-- Innovative Feature #3: Privacy-safe public adoption application tracker (zero PII!)
CREATE OR REPLACE FUNCTION public.get_adoption_inquiry_status(p_tracking_code text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    result jsonb;
BEGIN
    IF p_tracking_code IS NULL OR btrim(p_tracking_code) = '' THEN
        RETURN NULL;
    END IF;

    SELECT jsonb_build_object(
        'tracking_code', i.tracking_code,
        'pet_name', COALESCE(al.name, 'Companion'),
        'status', i.status,
        'updated_at', i.updated_at
    )
    INTO result
    FROM public.adoption_inquiries i
    LEFT JOIN public.adoption_listings al ON al.id = i.listing_id
    WHERE upper(i.tracking_code) = upper(btrim(p_tracking_code))
    LIMIT 1;

    RETURN result;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_adoption_inquiry_status(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_adoption_inquiry_status(text) TO anon, authenticated;

-- 5. Community comment moderation: edit own, delete own, post-owner hide/unhide
ALTER TABLE public.community_post_comments
    ADD COLUMN IF NOT EXISTS is_hidden boolean NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS hidden_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS is_flagged boolean NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS is_edited boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.enforce_community_comment_permissions()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    is_service_role boolean := current_setting('role', true) = 'service_role';
    v_uid uuid := auth.uid();
    v_is_admin boolean := false;
    v_is_author boolean := false;
    v_is_post_owner boolean := false;
    v_only_likes_change boolean := false;
BEGIN
    IF is_service_role OR v_uid IS NULL THEN
        NEW.updated_at := timezone('utc'::text, now());
        RETURN NEW;
    END IF;

    v_is_admin := public.is_admin();
    IF v_is_admin THEN
        IF NEW.is_hidden IS DISTINCT FROM OLD.is_hidden THEN
            NEW.hidden_by := CASE WHEN NEW.is_hidden THEN v_uid ELSE NULL END;
        END IF;
        NEW.updated_at := timezone('utc'::text, now());
        RETURN NEW;
    END IF;

    IF NEW.id IS DISTINCT FROM OLD.id
       OR NEW.post_id IS DISTINCT FROM OLD.post_id
       OR NEW.user_id IS DISTINCT FROM OLD.user_id
       OR NEW.parent_comment_id IS DISTINCT FROM OLD.parent_comment_id
       OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
        RAISE EXCEPTION 'Comment metadata is immutable.';
    END IF;

    v_is_author := (OLD.user_id = v_uid);
    SELECT EXISTS (
        SELECT 1 FROM public.community_posts p
        WHERE p.id = OLD.post_id AND p.user_id = v_uid
    ) INTO v_is_post_owner;

    v_only_likes_change := (
        NEW.content IS NOT DISTINCT FROM OLD.content
        AND NEW.is_hidden IS NOT DISTINCT FROM OLD.is_hidden
        AND NEW.hidden_by IS NOT DISTINCT FROM OLD.hidden_by
        AND NEW.is_flagged IS NOT DISTINCT FROM OLD.is_flagged
        AND NEW.is_edited IS NOT DISTINCT FROM OLD.is_edited
        AND NEW.likes_count IS DISTINCT FROM OLD.likes_count
    );

    IF v_only_likes_change THEN
        -- Allow atomic increment RPC / legacy like flow
        IF NEW.likes_count < 0 THEN
            NEW.likes_count := 0;
        END IF;
        NEW.updated_at := timezone('utc'::text, now());
        RETURN NEW;
    END IF;

    IF NOT v_is_author AND NOT v_is_post_owner THEN
        RAISE EXCEPTION 'Unauthorized to modify this comment.';
    END IF;

    IF (NEW.is_hidden IS DISTINCT FROM OLD.is_hidden OR NEW.hidden_by IS DISTINCT FROM OLD.hidden_by) THEN
        IF NOT v_is_post_owner THEN
            RAISE EXCEPTION 'Only the post author or an administrator may hide or unhide comments.';
        END IF;
        NEW.hidden_by := CASE WHEN NEW.is_hidden THEN v_uid ELSE NULL END;
    END IF;

    IF NEW.content IS DISTINCT FROM OLD.content THEN
        IF NOT v_is_author THEN
            RAISE EXCEPTION 'Only the comment author may edit comment text.';
        END IF;
        IF btrim(COALESCE(NEW.content, '')) = '' THEN
            RAISE EXCEPTION 'Comment content cannot be empty.';
        END IF;
        NEW.is_edited := true;
    END IF;

    NEW.updated_at := timezone('utc'::text, now());
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_enforce_community_comment_permissions ON public.community_post_comments;
CREATE TRIGGER trg_enforce_community_comment_permissions
    BEFORE UPDATE ON public.community_post_comments
    FOR EACH ROW
    EXECUTE FUNCTION public.enforce_community_comment_permissions();

DROP POLICY IF EXISTS "Allow authors to update comments" ON public.community_post_comments;
DROP POLICY IF EXISTS "Allow authors to delete comments" ON public.community_post_comments;
DROP POLICY IF EXISTS "comments_update_author_post_owner_or_admin" ON public.community_post_comments;
DROP POLICY IF EXISTS "comments_delete_author_or_admin" ON public.community_post_comments;

CREATE POLICY "comments_update_author_post_owner_or_admin"
    ON public.community_post_comments
    FOR UPDATE
    TO authenticated
    USING (
        (SELECT auth.uid()) = user_id
        OR EXISTS (
            SELECT 1 FROM public.community_posts p
            WHERE p.id = community_post_comments.post_id
              AND p.user_id = (SELECT auth.uid())
        )
        OR public.is_admin()
    )
    WITH CHECK (
        (SELECT auth.uid()) = user_id
        OR EXISTS (
            SELECT 1 FROM public.community_posts p
            WHERE p.id = community_post_comments.post_id
              AND p.user_id = (SELECT auth.uid())
        )
        OR public.is_admin()
    );

CREATE POLICY "comments_delete_author_or_admin"
    ON public.community_post_comments
    FOR DELETE
    TO authenticated
    USING ((SELECT auth.uid()) = user_id OR public.is_admin());

-- Atomic comment like increment helper (prevents read-modify-write race)
CREATE OR REPLACE FUNCTION public.increment_comment_likes(p_comment_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_likes integer;
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;
    UPDATE public.community_post_comments
    SET likes_count = COALESCE(likes_count, 0) + 1
    WHERE id = p_comment_id
    RETURNING likes_count INTO v_likes;
    RETURN COALESCE(v_likes, 0);
END;
$function$;

REVOKE ALL ON FUNCTION public.increment_comment_likes(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.increment_comment_likes(uuid) TO authenticated;

-- 6. Emergency QR phone privacy (Open Question #1 approved recommendation)
ALTER TABLE public.pets
    ADD COLUMN IF NOT EXISTS show_phone_on_emergency_qr boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.get_emergency_pet_dossier(p_pet_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    result jsonb;
BEGIN
    SELECT jsonb_build_object(
        'id', p.id,
        'name', p.name,
        'species', p.species,
        'breed', NULLIF(btrim(COALESCE(p.breed, '')), ''),
        'gender', NULLIF(btrim(COALESCE(p.gender, '')), ''),
        'weight_kg', p.weight_kg,
        'microchip_id', NULLIF(btrim(COALESCE(p.microchip_id, '')), ''),
        'health_status', NULLIF(btrim(COALESCE(p.health_status, '')), ''),
        'allergies', COALESCE(p.allergies, ARRAY[]::text[]),
        'chronic_conditions', COALESCE(p.chronic_conditions, ARRAY[]::text[]),
        'image_url', p.image_url,
        'owner_name', COALESCE(NULLIF(btrim(prof.full_name), ''), 'Pet Guardian'),
        'is_lost', lost.is_active,
        'phone_shared', (p.show_phone_on_emergency_qr OR lost.is_active) AND NULLIF(btrim(COALESCE(prof.phone, '')), '') IS NOT NULL,
        'owner_phone', CASE
            WHEN (p.show_phone_on_emergency_qr OR lost.is_active)
            THEN NULLIF(btrim(COALESCE(prof.phone, '')), '')
            ELSE NULL
        END,
        'owner_city', NULLIF(btrim(COALESCE(prof.city, '')), '')
    )
    INTO result
    FROM public.pets p
    LEFT JOIN public.profiles prof ON prof.id = p.owner_id
    CROSS JOIN LATERAL (
        SELECT EXISTS (
            SELECT 1 FROM public.lost_pet_alerts a
            WHERE a.pet_id = p.id AND upper(a.alert_status) = 'ACTIVE'
        ) AS is_active
    ) lost
    WHERE p.id = p_pet_id AND p.deleted_at IS NULL;

    RETURN result;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_emergency_pet_dossier(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_emergency_pet_dossier(uuid) TO anon, authenticated;

-- 7. Hardened vaccine certificate RPC (uses real vaccinations columns — NO clinic_name column!)
CREATE OR REPLACE FUNCTION public.get_public_vaccine_certificate(p_vaccine_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = 'public', 'extensions'
AS $function$
DECLARE
    payload jsonb;
BEGIN
    SELECT jsonb_build_object(
        'id', v.id,
        'pet_name', p.name,
        'pet_species', p.species,
        'pet_breed', NULLIF(btrim(COALESCE(p.breed, '')), ''),
        'microchip_id', NULLIF(btrim(COALESCE(p.microchip_id, '')), ''),
        'vaccine_name', v.vaccine_name,
        'batch_number', NULLIF(btrim(COALESCE(v.batch_number, '')), ''),
        'administered_date', v.administered_date,
        'next_due_date', v.next_due_date,
        'administered_by', COALESCE(NULLIF(btrim(v.administered_by), ''), 'PetConnect Partner Clinic'),
        'clinic_name', COALESCE(NULLIF(btrim(v.administered_by), ''), 'PetConnect Partner Clinic'),
        'notes', v.notes
    )
    INTO payload
    FROM public.vaccinations v
    JOIN public.pets p ON p.id = v.pet_id
    WHERE v.id = p_vaccine_id AND p.deleted_at IS NULL;

    IF payload IS NULL THEN
        RETURN NULL;
    END IF;

    RETURN payload || jsonb_build_object(
        'verification_hash',
        encode(extensions.digest(payload::text, 'sha256'), 'hex')
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.get_public_vaccine_certificate(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_vaccine_certificate(uuid) TO anon, authenticated;

-- 8. Lost pet alerts & sightings: drop broken legacy trigger, remove hardcoded
--    phone & random-pet fallback, fix status -> alert_status, add unique active index
DROP TRIGGER IF EXISTS on_lost_pet_sighting_created ON public.lost_pet_sightings;
DROP FUNCTION IF EXISTS public.notify_lost_pet_sighting();

CREATE OR REPLACE FUNCTION public.notify_owner_on_lost_pet_sighting()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    target_owner_id uuid;
    target_pet_name text;
BEGIN
    SELECT a.owner_id, p.name
      INTO target_owner_id, target_pet_name
    FROM public.lost_pet_alerts a
    JOIN public.pets p ON p.id = a.pet_id
    WHERE a.id = NEW.alert_id;

    IF target_owner_id IS NOT NULL THEN
        INSERT INTO public.user_notifications (
            id,
            user_id,
            title,
            body,
            notification_type,
            payload,
            is_read,
            created_at
        ) VALUES (
            gen_random_uuid(),
            target_owner_id,
            'Sighting Reported for ' || COALESCE(target_pet_name, 'your pet'),
            'A sighting of ' || COALESCE(target_pet_name, 'your pet')
                || ' was reported at ' || COALESCE(NEW.sighting_location, 'a reported location') || '.',
            'RESCUE',
            jsonb_build_object(
                'event_type', 'lost_pet_sighting',
                'alert_id', NEW.alert_id,
                'sighting_id', NEW.id,
                'location', NEW.sighting_location,
                'latitude', NEW.latitude,
                'longitude', NEW.longitude,
                'notes', NEW.notes,
                'reporter_name', NEW.reporter_name,
                'reporter_phone', NEW.reporter_phone
            ),
            false,
            now()
        );
    END IF;
    RETURN NEW;
END;
$function$;

CREATE UNIQUE INDEX IF NOT EXISTS idx_lost_pet_alerts_one_active_per_pet
    ON public.lost_pet_alerts (pet_id)
    WHERE upper(alert_status) = 'ACTIVE';

CREATE OR REPLACE FUNCTION public.get_public_lost_pet_alert(p_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    result jsonb;
BEGIN
    SELECT jsonb_build_object(
        'alert_id', a.id,
        'pet_id', a.pet_id,
        'alert_status', a.alert_status,
        'last_seen_location', a.last_seen_location,
        'latitude', a.latitude,
        'longitude', a.longitude,
        'last_seen_time', a.last_seen_time,
        'description', a.description,
        'contact_phone', COALESCE(
            NULLIF(btrim(a.contact_phone), ''),
            NULLIF(btrim(pr.phone), '')
        ),
        'reward_amount', a.reward_amount,
        'created_at', a.created_at,
        'pet_name', p.name,
        'pet_species', p.species,
        'pet_breed', p.breed,
        'pet_gender', p.gender,
        'pet_image_url', p.image_url,
        'owner_name', COALESCE(NULLIF(btrim(pr.full_name), ''), 'Pet Guardian'),
        'microchip_id', p.microchip_id
    )
    INTO result
    FROM public.lost_pet_alerts a
    JOIN public.pets p ON p.id = a.pet_id
    LEFT JOIN public.profiles pr ON pr.id = a.owner_id
    WHERE (a.id = p_id OR a.pet_id = p_id)
      AND p.deleted_at IS NULL
    ORDER BY
        CASE WHEN upper(a.alert_status) = 'ACTIVE' THEN 0 ELSE 1 END,
        a.created_at DESC
    LIMIT 1;

    RETURN result;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_public_lost_pet_alert(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_lost_pet_alert(uuid) TO anon, authenticated;

DROP FUNCTION IF EXISTS public.submit_public_lost_sighting(text, text, text, text, text);
CREATE OR REPLACE FUNCTION public.submit_public_lost_sighting(
    p_id text,
    p_location text,
    p_reporter_name text DEFAULT 'Passerby Helper',
    p_reporter_phone text DEFAULT NULL,
    p_notes text DEFAULT NULL,
    p_latitude double precision DEFAULT NULL,
    p_longitude double precision DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_alert_id uuid;
    v_sighting_id uuid;
BEGIN
    IF p_id IS NULL OR p_id !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Invalid lost-pet link identifier.');
    END IF;

    IF btrim(COALESCE(p_location, '')) = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Sighting location is required.');
    END IF;

    -- Match by alert ID first (only active alerts), then by pet ID (only active alerts)
    SELECT a.id INTO v_alert_id
    FROM public.lost_pet_alerts a
    WHERE a.id = p_id::uuid
      AND upper(a.alert_status) = 'ACTIVE'
    LIMIT 1;

    IF v_alert_id IS NULL THEN
        SELECT a.id INTO v_alert_id
        FROM public.lost_pet_alerts a
        WHERE a.pet_id = p_id::uuid
          AND upper(a.alert_status) = 'ACTIVE'
        ORDER BY a.created_at DESC
        LIMIT 1;
    END IF;

    IF v_alert_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'No active lost-pet alert was found for this link.');
    END IF;

    INSERT INTO public.lost_pet_sightings (
        id,
        alert_id,
        reporter_id,
        sighting_location,
        latitude,
        longitude,
        reporter_name,
        reporter_phone,
        notes,
        sighting_time,
        status
    ) VALUES (
        gen_random_uuid(),
        v_alert_id,
        auth.uid(),
        btrim(p_location),
        CASE WHEN p_latitude BETWEEN -90 AND 90 THEN p_latitude::numeric ELSE NULL END,
        CASE WHEN p_longitude BETWEEN -180 AND 180 THEN p_longitude::numeric ELSE NULL END,
        COALESCE(NULLIF(btrim(p_reporter_name), ''), 'Passerby Helper'),
        NULLIF(btrim(COALESCE(p_reporter_phone, '')), ''),
        NULLIF(btrim(COALESCE(p_notes, '')), ''),
        now(),
        'UNVERIFIED'
    )
    RETURNING id INTO v_sighting_id;

    RETURN jsonb_build_object(
        'success', true,
        'sighting_id', v_sighting_id,
        'alert_id', v_alert_id
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.submit_public_lost_sighting(text, text, text, text, text, double precision, double precision) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.submit_public_lost_sighting(text, text, text, text, text, double precision, double precision) TO anon, authenticated;

-- 9. Public aggregate stats RPC (fixes uppercase ACTIVE + soft-deleted pets)
CREATE OR REPLACE FUNCTION public.get_public_portal_stats()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
    SELECT jsonb_build_object(
        'active_adoptions', (
            SELECT count(*)::int
            FROM public.adoption_listings
            WHERE lower(status) = 'active'
        ),
        'active_lost_alerts', (
            SELECT count(*)::int
            FROM public.lost_pet_alerts
            WHERE upper(alert_status) = 'ACTIVE'
        ),
        'registered_pets', (
            SELECT count(*)::int
            FROM public.pets
            WHERE deleted_at IS NULL
        ),
        'logged_vaccinations', (
            SELECT count(*)::int
            FROM public.vaccinations v
            JOIN public.pets p ON p.id = v.pet_id
            WHERE p.deleted_at IS NULL
        )
    );
$function$;

REVOKE ALL ON FUNCTION public.get_public_portal_stats() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_portal_stats() TO anon, authenticated;

-- 10. Safe bookable veterinarians RPC for Pet Owners & AI Chat booking
--     Returns clinic & vet directory without private phones/emails/licenses.
CREATE OR REPLACE FUNCTION public.get_bookable_veterinarians()
RETURNS TABLE (
    clinic_id uuid,
    clinic_name text,
    clinic_city text,
    vet_id uuid,
    vet_name text,
    specialization text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    RETURN QUERY
    WITH staff_rows AS (
        SELECT
            vc.id AS r_clinic_id,
            vc.name AS r_clinic_name,
            COALESCE(NULLIF(btrim(vc.address), ''), 'Local Clinic') AS r_clinic_city,
            pr.id AS r_vet_id,
            COALESCE(NULLIF(btrim(pr.full_name), ''), vc.name || ' Veterinarian') AS r_vet_name,
            CASE
                WHEN length(btrim(COALESCE(pr.bio, ''))) BETWEEN 1 AND 60 THEN btrim(pr.bio)
                ELSE 'General Veterinary Care'
            END AS r_specialization
        FROM public.clinic_staff cs
        JOIN public.vet_clinics vc ON vc.id = cs.clinic_id
        JOIN public.profiles pr ON pr.id = cs.user_id
        WHERE cs.is_active = true
          AND COALESCE(pr.is_suspended, false) = false
    ),
    owner_fallback AS (
        SELECT
            vc.id AS r_clinic_id,
            vc.name AS r_clinic_name,
            COALESCE(NULLIF(btrim(vc.address), ''), 'Local Clinic') AS r_clinic_city,
            pr.id AS r_vet_id,
            COALESCE(NULLIF(btrim(pr.full_name), ''), vc.name || ' Veterinarian') AS r_vet_name,
            CASE
                WHEN length(btrim(COALESCE(pr.bio, ''))) BETWEEN 1 AND 60 THEN btrim(pr.bio)
                ELSE 'General Veterinary Care'
            END AS r_specialization
        FROM public.vet_clinics vc
        JOIN public.profiles pr ON pr.id = vc.owner_id
        WHERE COALESCE(pr.is_suspended, false) = false
          AND NOT EXISTS (
              SELECT 1 FROM staff_rows sr
              WHERE sr.r_clinic_id = vc.id AND sr.r_vet_id = pr.id
          )
    )
    SELECT
        u.r_clinic_id,
        u.r_clinic_name,
        u.r_clinic_city,
        u.r_vet_id,
        u.r_vet_name,
        u.r_specialization
    FROM (
        SELECT * FROM staff_rows
        UNION ALL
        SELECT * FROM owner_fallback
    ) u
    ORDER BY u.r_clinic_name ASC, u.r_vet_name ASC;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_bookable_veterinarians() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_bookable_veterinarians() FROM anon;
GRANT EXECUTE ON FUNCTION public.get_bookable_veterinarians() TO authenticated;

-- Ensure clinic owners (even without clinic_staff rows) can see/update their appointments
DROP POLICY IF EXISTS "Pet owners and Vets view appointments" ON public.appointments;
CREATE POLICY "Pet owners and Vets view appointments"
    ON public.appointments
    FOR SELECT
    TO authenticated
    USING (
        veterinarian_id = (SELECT auth.uid())
        OR public.is_clinic_owner(clinic_id)
        OR EXISTS (
            SELECT 1 FROM public.pets
            WHERE pets.id = appointments.pet_id
              AND pets.owner_id = (SELECT auth.uid())
        )
        OR EXISTS (
            SELECT 1 FROM public.clinic_staff
            WHERE clinic_staff.clinic_id = appointments.clinic_id
              AND clinic_staff.user_id = (SELECT auth.uid())
        )
        OR public.is_admin()
    );

DROP POLICY IF EXISTS "Vets and Pet owners update appointments" ON public.appointments;
CREATE POLICY "Vets and Pet owners update appointments"
    ON public.appointments
    FOR UPDATE
    TO authenticated
    USING (
        veterinarian_id = (SELECT auth.uid())
        OR public.is_clinic_owner(clinic_id)
        OR EXISTS (
            SELECT 1 FROM public.pets
            WHERE pets.id = appointments.pet_id
              AND pets.owner_id = (SELECT auth.uid())
        )
        OR EXISTS (
            SELECT 1 FROM public.clinic_staff
            WHERE clinic_staff.clinic_id = appointments.clinic_id
              AND clinic_staff.user_id = (SELECT auth.uid())
        )
        OR public.is_admin()
    );

-- 11. Per-user community post likes + atomic toggle_post_like RPC
CREATE TABLE IF NOT EXISTS public.community_post_likes (
    post_id uuid NOT NULL REFERENCES public.community_posts(id) ON DELETE CASCADE,
    user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (post_id, user_id)
);

ALTER TABLE public.community_post_likes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "community_post_likes_select_own" ON public.community_post_likes;
DROP POLICY IF EXISTS "community_post_likes_insert_own" ON public.community_post_likes;
DROP POLICY IF EXISTS "community_post_likes_delete_own" ON public.community_post_likes;

CREATE POLICY "community_post_likes_select_own"
    ON public.community_post_likes
    FOR SELECT
    TO authenticated
    USING (user_id = (SELECT auth.uid()));

CREATE POLICY "community_post_likes_insert_own"
    ON public.community_post_likes
    FOR INSERT
    TO authenticated
    WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY "community_post_likes_delete_own"
    ON public.community_post_likes
    FOR DELETE
    TO authenticated
    USING (user_id = (SELECT auth.uid()));

CREATE OR REPLACE FUNCTION public.toggle_post_like(p_post_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_uid uuid := auth.uid();
    v_liked boolean;
    v_count integer;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.community_posts WHERE id = p_post_id) THEN
        RAISE EXCEPTION 'Post not found';
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.community_post_likes
        WHERE post_id = p_post_id AND user_id = v_uid
    ) THEN
        DELETE FROM public.community_post_likes
        WHERE post_id = p_post_id AND user_id = v_uid;

        UPDATE public.community_posts
        SET likes_count = GREATEST(0, COALESCE(likes_count, 0) - 1)
        WHERE id = p_post_id
        RETURNING likes_count INTO v_count;
        v_liked := false;
    ELSE
        INSERT INTO public.community_post_likes (post_id, user_id)
        VALUES (p_post_id, v_uid)
        ON CONFLICT (post_id, user_id) DO NOTHING;

        UPDATE public.community_posts
        SET likes_count = COALESCE(likes_count, 0) + 1
        WHERE id = p_post_id
        RETURNING likes_count INTO v_count;
        v_liked := true;
    END IF;

    RETURN jsonb_build_object(
        'liked', v_liked,
        'likes_count', COALESCE(v_count, 0)
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.toggle_post_like(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.toggle_post_like(uuid) TO authenticated;

-- Harden legacy increment_post_likes so it requires auth and is idempotent per user
CREATE OR REPLACE FUNCTION public.increment_post_likes(post_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_uid uuid := auth.uid();
    v_inserted integer;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    INSERT INTO public.community_post_likes (post_id, user_id)
    VALUES (post_id, v_uid)
    ON CONFLICT (post_id, user_id) DO NOTHING;

    GET DIAGNOSTICS v_inserted = ROW_COUNT;
    IF v_inserted > 0 THEN
        UPDATE public.community_posts
        SET likes_count = COALESCE(likes_count, 0) + 1
        WHERE id = post_id;
    END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.increment_post_likes(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.increment_post_likes(uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.increment_post_likes(uuid) TO authenticated;

-- 12. Innovative Feature #2: Foster-to-Adopter 1-Tap Passport Handoff
--     Allow prevent_pet_owner_spoofing() ONLY inside this verified handoff RPC
CREATE OR REPLACE FUNCTION public.prevent_pet_owner_spoofing()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF auth.uid() IS NOT NULL THEN
            NEW.owner_id := auth.uid();
        END IF;
    ELSIF TG_OP = 'UPDATE' THEN
        IF NEW.owner_id IS DISTINCT FROM OLD.owner_id THEN
            IF current_setting('role', true) = 'service_role'
               OR (current_setting('app.adoption_handoff', true) = 'true' AND OLD.owner_id = auth.uid())
               OR EXISTS (
                   SELECT 1 FROM public.profiles
                   WHERE id = auth.uid() AND role = 'administrator'
               ) THEN
                RETURN NEW;
            END IF;
            RAISE EXCEPTION 'Unauthorized: Pet ownership transfer requires administrative privilege or verified adoption handoff.';
        END IF;
    END IF;
    RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.transfer_adopted_pet_passport(
    p_listing_id uuid,
    p_new_owner_email text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_uid uuid := auth.uid();
    v_listing_owner_id uuid;
    v_pet_id uuid;
    v_pet_name text;
    v_new_owner_id uuid;
    v_new_owner_name text;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    SELECT al.owner_id, al.pet_id
      INTO v_listing_owner_id, v_pet_id
    FROM public.adoption_listings al
    WHERE al.id = p_listing_id;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Adoption listing not found.');
    END IF;

    IF v_listing_owner_id <> v_uid AND NOT public.is_admin() THEN
        RETURN jsonb_build_object('success', false, 'error', 'Only the listing owner can hand off this passport.');
    END IF;

    IF v_pet_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'This listing is not linked to a registered pet passport yet.');
    END IF;

    SELECT pr.id, COALESCE(NULLIF(btrim(pr.full_name), ''), pr.email)
      INTO v_new_owner_id, v_new_owner_name
    FROM public.profiles pr
    WHERE lower(pr.email) = lower(btrim(COALESCE(p_new_owner_email, '')))
      AND COALESCE(pr.is_suspended, false) = false
    LIMIT 1;

    IF v_new_owner_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'No active PetConnect account matches that email address.');
    END IF;

    IF v_new_owner_id = v_listing_owner_id THEN
        RETURN jsonb_build_object('success', false, 'error', 'Enter the adopter''s email address (different from your own).');
    END IF;

    SELECT p.name INTO v_pet_name
    FROM public.pets p
    WHERE p.id = v_pet_id AND p.deleted_at IS NULL;

    IF v_pet_name IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Linked pet profile could not be found.');
    END IF;

    PERFORM set_config('app.adoption_handoff', 'true', true);
    UPDATE public.pets
    SET owner_id = v_new_owner_id,
        updated_at = timezone('utc'::text, now())
    WHERE id = v_pet_id;
    PERFORM set_config('app.adoption_handoff', '', true);

    UPDATE public.adoption_listings
    SET status = 'adopted',
        updated_at = now()
    WHERE id = p_listing_id;

    INSERT INTO public.user_notifications (
        id,
        user_id,
        title,
        body,
        notification_type,
        payload,
        is_read,
        created_at
    ) VALUES (
        gen_random_uuid(),
        v_new_owner_id,
        'Pet Passport Received: ' || v_pet_name,
        v_pet_name || '''s complete health passport, vaccinations, and microchip record have been transferred to your account.',
        'ADOPTION',
        jsonb_build_object(
            'event_type', 'passport_handoff',
            'pet_id', v_pet_id,
            'listing_id', p_listing_id
        ),
        false,
        now()
    );

    RETURN jsonb_build_object(
        'success', true,
        'pet_id', v_pet_id,
        'pet_name', v_pet_name,
        'new_owner_name', v_new_owner_name
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.transfer_adopted_pet_passport(uuid, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.transfer_adopted_pet_passport(uuid, text) FROM anon;
GRANT EXECUTE ON FUNCTION public.transfer_adopted_pet_passport(uuid, text) TO authenticated;
