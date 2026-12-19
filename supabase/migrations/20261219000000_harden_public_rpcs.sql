-- ============================================================================
-- PetConnect AI: Public RPC & PII Hardening Migration
-- 1. Prevent anonymous bulk enumeration of vw_public_emergency_pet
-- 2. Return server-computed SHA-256 digest from get_public_vaccine_certificate
-- 3. Restrict direct anonymous reads on adoption_inquiries (write-only for anon)
-- ============================================================================

-- 1. Revoke bulk SELECT on vw_public_emergency_pet from anon so attackers
--    cannot enumerate all pets and owner phone numbers in the database.
--    Single-pet lookups must go through get_emergency_pet_dossier(p_pet_id uuid).
REVOKE SELECT ON public.vw_public_emergency_pet FROM anon;

-- Ensure pgcrypto is available for digest calculation
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 2. Harden get_public_vaccine_certificate to include a canonical SHA-256 digest
CREATE OR REPLACE FUNCTION public.get_public_vaccine_certificate(p_vaccine_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
    result JSONB;
    canonical TEXT;
BEGIN
    SELECT
        jsonb_build_object(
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
        ),
        concat_ws(
            '|',
            v.id::text,
            COALESCE(p.name, ''),
            COALESCE(v.vaccine_name, ''),
            COALESCE(v.batch_number, ''),
            COALESCE(v.administered_date::text, ''),
            COALESCE(v.next_due_date::text, ''),
            COALESCE(v.administered_by, '')
        )
    INTO result, canonical
    FROM public.vaccinations v
    JOIN public.pets p ON p.id = v.pet_id
    WHERE v.id = p_vaccine_id AND p.deleted_at IS NULL;

    IF result IS NULL THEN
        RETURN NULL;
    END IF;

    RETURN result || jsonb_build_object(
        'verification_hash',
        encode(digest(canonical, 'sha256'), 'hex')
    );
END;
$function$;

GRANT EXECUTE ON FUNCTION public.get_public_vaccine_certificate(uuid) TO anon, authenticated;

-- 3. Restrict adoption_inquiries reads: anonymous web visitors may submit
--    applications (INSERT), while only authenticated listing owners or admins
--    may read applicant PII (name, phone, housing details).
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_tables
        WHERE schemaname = 'public' AND tablename = 'adoption_inquiries'
    ) THEN
        ALTER TABLE public.adoption_inquiries ENABLE ROW LEVEL SECURITY;

        DROP POLICY IF EXISTS "Public read adoption_inquiries" ON public.adoption_inquiries;
        DROP POLICY IF EXISTS "Anon insert adoption_inquiries" ON public.adoption_inquiries;
        DROP POLICY IF EXISTS "Owner read own listing inquiries" ON public.adoption_inquiries;

        CREATE POLICY "Anon insert adoption_inquiries"
            ON public.adoption_inquiries
            FOR INSERT
            TO anon, authenticated
            WITH CHECK (status = 'pending');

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
            );
    END IF;
END $$;
