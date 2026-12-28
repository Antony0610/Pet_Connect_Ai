-- Public aggregate portal counters for the unauthenticated web landing page.
-- Strictly returns non-PII integer totals so owner-only RLS on public.pets and
-- public.vaccinations does not silently display 0 to anonymous visitors.

CREATE OR REPLACE FUNCTION public.get_public_portal_stats()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT jsonb_build_object(
    'active_adoptions', (
      SELECT count(*)::int
      FROM public.adoption_listings
      WHERE status = 'active'
    ),
    'active_lost_alerts', (
      SELECT count(*)::int
      FROM public.lost_pet_alerts
      WHERE alert_status = 'active'
    ),
    'registered_pets', (
      SELECT count(*)::int
      FROM public.pets
    ),
    'logged_vaccinations', (
      SELECT count(*)::int
      FROM public.vaccinations
    )
  );
$$;

REVOKE ALL ON FUNCTION public.get_public_portal_stats() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_portal_stats() TO anon, authenticated;
