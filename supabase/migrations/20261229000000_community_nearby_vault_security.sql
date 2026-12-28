-- Phase 2: Community discoverability, Nearby RPC, Vault storage owner-read policy,
-- and removal of over-permissive anonymous pet-avatars upload/update policies.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS is_discoverable boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS share_coarse_location boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS discovery_radius_km double precision NOT NULL DEFAULT 15;

CREATE INDEX IF NOT EXISTS idx_community_posts_created_at_desc
  ON public.community_posts (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_pet_documents_pet_created_desc
  ON public.pet_documents (pet_id, created_at DESC);

DROP POLICY IF EXISTS "Public and anon upload pet-avatars" ON storage.objects;
DROP POLICY IF EXISTS "Public and anon update pet-avatars" ON storage.objects;

DROP POLICY IF EXISTS "Owner read linked pet health-documents" ON storage.objects;
CREATE POLICY "Owner read linked pet health-documents"
ON storage.objects FOR SELECT TO authenticated
USING (
  bucket_id = 'health-documents'
  AND EXISTS (
    SELECT 1
    FROM public.pet_documents pd
    JOIN public.pets p ON p.id = pd.pet_id
    WHERE p.owner_id = (SELECT auth.uid())
      AND pd.file_path = storage.objects.name
  )
);

DROP POLICY IF EXISTS "Owner read linked pet vaccination-certificates" ON storage.objects;
CREATE POLICY "Owner read linked pet vaccination-certificates"
ON storage.objects FOR SELECT TO authenticated
USING (
  bucket_id = 'vaccination-certificates'
  AND EXISTS (
    SELECT 1
    FROM public.pet_documents pd
    JOIN public.pets p ON p.id = pd.pet_id
    WHERE p.owner_id = (SELECT auth.uid())
      AND pd.file_path = storage.objects.name
  )
);

CREATE OR REPLACE FUNCTION public.get_nearby_pet_companions(
  p_viewer_lat double precision DEFAULT NULL,
  p_viewer_lng double precision DEFAULT NULL,
  p_radius_km double precision DEFAULT 15,
  p_limit integer DEFAULT 20
)
RETURNS TABLE (
  owner_id uuid,
  owner_name text,
  owner_avatar_url text,
  role text,
  city text,
  pet_id uuid,
  pet_name text,
  pet_species text,
  pet_breed text,
  pet_image_url text,
  distance_km double precision,
  match_type text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_role text;
  v_city text;
  v_lat double precision;
  v_lng double precision;
  v_radius double precision := GREATEST(1, LEAST(COALESCE(p_radius_km, 15), 250));
  v_limit integer := GREATEST(1, LEAST(COALESCE(p_limit, 20), 50));
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT p.role, p.city, p.latitude, p.longitude
    INTO v_role, v_city, v_lat, v_lng
  FROM public.profiles p
  WHERE p.id = v_uid;

  IF p_viewer_lat IS NOT NULL AND p_viewer_lng IS NOT NULL
     AND p_viewer_lat BETWEEN -90 AND 90
     AND p_viewer_lng BETWEEN -180 AND 180 THEN
    v_lat := p_viewer_lat;
    v_lng := p_viewer_lng;
  END IF;

  RETURN QUERY
  WITH candidates AS (
    SELECT
      pr.id AS c_owner_id,
      COALESCE(NULLIF(btrim(pr.full_name), ''), 'Community Member') AS c_owner_name,
      pr.avatar_url AS c_owner_avatar_url,
      pr.role AS c_role,
      pr.city AS c_city,
      pet.id AS c_pet_id,
      pet.name AS c_pet_name,
      pet.species AS c_pet_species,
      pet.breed AS c_pet_breed,
      pet.image_url AS c_pet_image_url,
      CASE
        WHEN v_lat IS NOT NULL AND v_lng IS NOT NULL
             AND pr.share_coarse_location = true
             AND pr.latitude IS NOT NULL AND pr.longitude IS NOT NULL THEN
          round((
            6371.0 * 2.0 * asin(sqrt(LEAST(1.0, GREATEST(0.0,
              power(sin(radians((pr.latitude - v_lat) / 2.0)), 2) +
              cos(radians(v_lat)) * cos(radians(pr.latitude)) *
              power(sin(radians((pr.longitude - v_lng) / 2.0)), 2)
            ))))
          )::numeric, 1)::double precision
        ELSE NULL
      END AS c_distance_km,
      CASE
        WHEN v_lat IS NOT NULL AND v_lng IS NOT NULL
             AND pr.share_coarse_location = true
             AND pr.latitude IS NOT NULL AND pr.longitude IS NOT NULL THEN 'gps_radius'
        WHEN v_city IS NOT NULL AND btrim(v_city) <> ''
             AND pr.city IS NOT NULL AND btrim(pr.city) <> ''
             AND lower(btrim(pr.city)) = lower(btrim(v_city)) THEN 'same_city'
        ELSE 'none'
      END AS c_match_type
    FROM public.profiles pr
    LEFT JOIN LATERAL (
      SELECT p2.id, p2.name, p2.species, p2.breed, p2.image_url
      FROM public.pets p2
      WHERE p2.owner_id = pr.id
        AND p2.deleted_at IS NULL
      ORDER BY p2.created_at ASC
      LIMIT 1
    ) pet ON true
    WHERE pr.id <> v_uid
      AND COALESCE(pr.is_suspended, false) = false
      AND pr.role <> 'administrator'
      AND pr.is_discoverable = true
      AND (
        (v_role = 'volunteer_rescue' AND pr.role IN ('volunteer_rescue', 'pet_owner'))
        OR (v_role = 'veterinarian' AND pr.role = 'pet_owner')
        OR (v_role NOT IN ('volunteer_rescue', 'veterinarian') AND pr.role = 'pet_owner')
      )
  )
  SELECT
    c.c_owner_id,
    c.c_owner_name,
    c.c_owner_avatar_url,
    c.c_role,
    c.c_city,
    c.c_pet_id,
    c.c_pet_name,
    c.c_pet_species,
    c.c_pet_breed,
    c.c_pet_image_url,
    c.c_distance_km,
    c.c_match_type
  FROM candidates c
  WHERE
    (c.c_match_type = 'gps_radius' AND c.c_distance_km <= v_radius)
    OR c.c_match_type = 'same_city'
  ORDER BY
    CASE c.c_match_type WHEN 'gps_radius' THEN 0 WHEN 'same_city' THEN 1 ELSE 2 END,
    c.c_distance_km ASC NULLS LAST,
    c.c_owner_name ASC
  LIMIT v_limit;
END;
$$;

REVOKE ALL ON FUNCTION public.get_nearby_pet_companions(double precision, double precision, double precision, integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_nearby_pet_companions(double precision, double precision, double precision, integer) FROM anon;
GRANT EXECUTE ON FUNCTION public.get_nearby_pet_companions(double precision, double precision, double precision, integer) TO authenticated;
