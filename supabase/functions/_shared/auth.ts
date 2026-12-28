import { createClient, type SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

export interface AuthenticatedContext {
  userId: string;
  userClient: SupabaseClient;
}

const RATE_LIMIT_WINDOW_MS = 60_000;
const RATE_LIMIT_MAX_REQUESTS = 30;
const MAX_TRACKED_USERS = 5_000;
const requestLog = new Map<string, number[]>();

/**
 * Lightweight per-isolate sliding-window rate limiter with bounded map eviction.
 * Note: For strict multi-region enforcement, back this with a Postgres/Redis counter.
 */
export function checkRateLimit(
  userId: string,
  maxRequests: number = RATE_LIMIT_MAX_REQUESTS,
): boolean {
  const now = Date.now();
  // Periodically evict stale keys so map memory stays bounded.
  if (requestLog.size > MAX_TRACKED_USERS) {
    for (const [k, ts] of requestLog.entries()) {
      const fresh = ts.filter((t) => now - t < RATE_LIMIT_WINDOW_MS);
      if (fresh.length === 0) {
        requestLog.delete(k);
      } else {
        requestLog.set(k, fresh);
      }
    }
  }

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
 * Verifies the caller's Supabase JWT and returns a least-privilege RLS-scoped client.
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

  return {
    ctx: {
      userId: data.user.id,
      userClient,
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

  if (error || !data) {
    return { pet: null, forbidden: true };
  }
  return { pet: data as unknown as T, forbidden: false };
}
