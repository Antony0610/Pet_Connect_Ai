import { createClient } from '@supabase/supabase-js';

export const SUPABASE_URL = (import.meta.env.VITE_SUPABASE_URL ?? '').trim();
export const SUPABASE_ANON_KEY = (
  import.meta.env.VITE_SUPABASE_ANON_KEY ?? ''
).trim();

export const isSupabaseConfigured =
  SUPABASE_URL.length > 0 && SUPABASE_ANON_KEY.length > 0;

if (!isSupabaseConfigured) {
  console.error(
    'Missing VITE_SUPABASE_URL or VITE_SUPABASE_ANON_KEY environment variables. ' +
      'Configure them in web_portal/.env (local) or Vercel Project Settings.',
  );
}

// Use a non-routable placeholder only when unconfigured so the UI can render
// an explicit setup notice instead of crashing to a blank white screen.
export const supabase = createClient(
  isSupabaseConfigured ? SUPABASE_URL : 'https://unconfigured.invalid',
  isSupabaseConfigured ? SUPABASE_ANON_KEY : 'unconfigured',
);
