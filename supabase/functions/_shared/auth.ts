import { createClient, type SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

export interface AuthenticatedContext {
  userId: string;
  userClient: SupabaseClient;
  adminClient: SupabaseClient | null;
}

const RATE_LIMIT_WINDOW_MS = 60_000;
const RATE_LIMIT_MAX_REQUESTS = 30;
const requestLog = new Map<string, number[]>();

/**
 * Lightweight per-isolate sliding-window rate limiter keyed by user ID.
 * Note: For strict multi-region enforcement, back this with a Postgres/Redis counter.
 */
export function checkRateLimit(
  userId: string,
  maxRequests: number = RATE_LIMIT_MAX_REQUESTS,
): boolean {
  const now = Date.now();
  const timestamps = (requestLog.get(userId) ?? []).filter(
    (t) => now - t < RATE_LIMIT_WINDOW_MS,
  );
  if (timestamps.length >= maxRequests) {
    requestLog.set(userId, timestamps);
    return false;
  }
  timestamps.push(now);
  requestLog.set(userId, timestamps);
  return true;
}

/**
 * Verifies the caller's Supabase JWT and returns scoped user + optional admin clients.
 * Rejects unauthenticated requests so Edge Functions cannot be abused anonymously.
 */
export async function requireAuth(
  req: Request,
): Promise<{ ctx?: AuthenticatedContext; error?: string; status?: number }> {
  const authHeader = req.headers.get("authorization") ?? "";
  if (!authHeader.toLowerCase().startsWith("bearer ")) {
    return { error: "Missing Bearer authorization token.", status: 401 };
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

  if (!supabaseUrl || !supabaseAnonKey) {
    return { error: "Server authentication is not configured.", status: 500 };
  }

  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });

  const { data, error } = await userClient.auth.getUser();
  if (error || !data?.user?.id) {
    return { error: "Invalid or expired authentication token.", status: 401 };
  }

  const adminClient = supabaseServiceKey
    ? createClient(supabaseUrl, supabaseServiceKey)
    : null;

  return {
    ctx: {
      userId: data.user.id,
      userClient,
      adminClient,
    },
  };
}

/**
 * Verifies that `petId` is accessible to the authenticated user.
 * Uses the caller's JWT-scoped client so PostgreSQL RLS enforces ownership/sharing.
 */
export async function fetchAuthorizedPet<T extends Record<string, unknown>>(
  ctx: AuthenticatedContext,
  petId: string,
  columns: string,
): Promise<{ pet: T | null; forbidden: boolean }> {
  const { data, error } = await ctx.userClient
    .from("pets")
    .select(columns)
    .eq("id", petId)
    .maybeSingle();

  if (error) {
    return { pet: null, forbidden: true };
  }
  if (!data) {
    return { pet: null, forbidden: true };
  }
  return { pet: data as unknown as T, forbidden: false };
}
