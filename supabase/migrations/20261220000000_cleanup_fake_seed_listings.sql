-- ============================================================================
-- PetConnect AI: Remove Auto-Seeded Fake Adoption Listings
-- Safely deletes ONLY the 5 hardcoded demo UUIDs previously seeded by the app.
-- All real user-created adoption listings remain untouched.
-- ============================================================================

DELETE FROM public.adoption_listings
WHERE id IN (
  'e2831d10-8b43-4f9e-a89c-567e89ab1001',
  'e2831d10-8b43-4f9e-a89c-567e89ab1002',
  'e2831d10-8b43-4f9e-a89c-567e89ab1003',
  'e2831d10-8b43-4f9e-a89c-567e89ab1004',
  'e2831d10-8b43-4f9e-a89c-567e89ab1005'
);
