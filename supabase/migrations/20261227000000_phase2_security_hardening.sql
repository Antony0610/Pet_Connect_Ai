-- ============================================================================
-- PetConnect AI: Phase 2 Security Hardening Migration
-- 1. Close bulk PII exposure on vw_public_emergency_pet for `authenticated`
-- 2. Harden public SECURITY DEFINER RPCs (REVOKE PUBLIC, fixed search_path,
--    extensions.digest schema safety, full canonical vaccine digest, no fake
--    microchip claim)
-- 3. Prevent non-admin client privilege escalation on public.profiles
--    (protects `role` and `is_suspended` columns)
-- 4. Tighten adoption_inquiries RLS (active listing check + admin SELECT)
-- ============================================================================

-- 1. Revoke bulk SELECT on vw_public_emergency_pet from PUBLIC, anon, AND authenticated.
--    Single-pet emergency lookups MUST go through get_emergency_pet_dossier(uuid).
REVOKE ALL ON public.vw_public_emergency_pet FROM PUBLIC, anon, authenticated;

-- 2. Harden get_emergency_pet_dossier(uuid)
CREATE OR REPLACE FUNCTION public.get_emergency_pet_dossier(p_pet_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    result JSONB;
BEGIN
    SELECT jsonb_build_object(
        'id', p.id,
        'name', p.name,
        'species', p.species,
        'breed', COALESCE(p.breed, 'Standard Breed'),
        'gender', COALESCE(p.gender, 'Not specified'),
        'weight_kg', p.weight_kg,
        'microchip_id', COALESCE(p.microchip_id, 'Not recorded'),
        'health_status', COALESCE(p.health_status, 'Not recorded'),
        'allergies', COALESCE(p.allergies, ARRAY[]::TEXT[]),
        'chronic_conditions', COALESCE(p.chronic_conditions, ARRAY[]::TEXT[]),
        'image_url', p.image_url,
        'owner_name', COALESCE(prof.full_name, 'Pet Guardian'),
        'owner_phone', COALESCE(prof.phone, 'Not shared publicly'),
        'owner_city', COALESCE(prof.city, 'Not specified')
    )
    INTO result
    FROM public.pets p
    LEFT JOIN public.profiles prof ON prof.id = p.owner_id
    WHERE p.id = p_pet_id AND p.deleted_at IS NULL;

    RETURN result;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_emergency_pet_dossier(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_emergency_pet_dossier(uuid) TO anon, authenticated;

-- 3. Harden get_public_vaccine_certificate(uuid)
--    Fixes pgcrypto lookup via `extensions` schema and hashes canonical JSON
--    covering all displayed fields. (For full tamper-evidence, upgrade to
--    HMAC-SHA256 using a server-side Vault secret or Ed25519 signature.)
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

CREATE OR REPLACE FUNCTION public.get_public_vaccine_certificate(p_vaccine_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $function$
DECLARE
    payload JSONB;
BEGIN
    SELECT jsonb_build_object(
        'id', v.id,
        'pet_name', p.name,
        'pet_species', p.species,
        'pet_breed', p.breed,
        'microchip_id', COALESCE(p.microchip_id, 'Not recorded'),
        'vaccine_name', v.vaccine_name,
        'batch_number', v.batch_number,
        'administered_date', v.administered_date,
        'next_due_date', v.next_due_date,
        'administered_by', v.administered_by,
        'clinic_name', COALESCE(v.clinic_name, 'PetConnect Partner Clinic')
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

-- 4. Guard public.profiles against client-side privilege escalation
CREATE OR REPLACE FUNCTION public.protect_profile_privileged_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    is_service_role BOOLEAN := current_setting('role', true) = 'service_role';
    caller_is_admin BOOLEAN := false;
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
            RAISE EXCEPTION 'Only administrators may modify account roles.';
        END IF;
        IF NEW.is_suspended IS DISTINCT FROM OLD.is_suspended THEN
            RAISE EXCEPTION 'Only administrators may modify account suspension status.';
        END IF;
        IF NEW.id IS DISTINCT FROM OLD.id THEN
            RAISE EXCEPTION 'Profile ID is immutable.';
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_protect_profile_privileged_columns ON public.profiles;
CREATE TRIGGER trg_protect_profile_privileged_columns
    BEFORE INSERT OR UPDATE ON public.profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_profile_privileged_columns();

-- 5. Tighten adoption_inquiries policies (active listing check + admin SELECT)
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_tables
        WHERE schemaname = 'public' AND tablename = 'adoption_inquiries'
    ) THEN
        ALTER TABLE public.adoption_inquiries ENABLE ROW LEVEL SECURITY;

        DROP POLICY IF EXISTS "Anon insert adoption_inquiries" ON public.adoption_inquiries;
        DROP POLICY IF EXISTS "Owner read own listing inquiries" ON public.adoption_inquiries;

        CREATE POLICY "Anon insert adoption_inquiries"
            ON public.adoption_inquiries
            FOR INSERT
            TO anon, authenticated
            WITH CHECK (
                status = 'pending'
                AND EXISTS (
                    SELECT 1 FROM public.adoption_listings al
                    WHERE al.id = adoption_inquiries.listing_id
                      AND al.status = 'active'
                )
            );

        CREATE POLICY "Owner read own listing inquiries"
            ON public.adoption_inquiries
            FOR SELECT
            TO authenticated
            USING (
                EXISTS (
                    SELECT 1 FROM public.adoption_listings al
                    WHERE al.id = adoption_inquiries.listing_id
                      AND al.owner_id = auth.uid()
                )
                OR EXISTS (
                    SELECT 1 FROM public.profiles p
                    WHERE p.id = auth.uid()
                      AND p.role = 'administrator'
                )
            );
    END IF;
END $$;
