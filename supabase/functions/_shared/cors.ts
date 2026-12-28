/**
 * Strict CORS allowlist helper shared across Supabase Edge Functions.
 *
 * Avoids wildcard preview regexes (which permit attacker-owned Vercel projects)
 * and enforces HTTPS for non-local production hosts.
 */
const DEFAULT_ALLOWED_ORIGINS = new Set<string>([
  "https://petconnectai.vercel.app",
  "https://petconnect-ai.vercel.app",
]);

function getAllowedOrigins(): Set<string> {
  const configured = (Deno.env.get("ALLOWED_ORIGINS") ?? "")
    .split(",")
    .map((o) => o.trim().toLowerCase().replace(/\/+$/, ""))
    .filter(Boolean);
  const allowLocal = Deno.env.get("ALLOW_LOCALHOST_CORS") === "true";

  const set = new Set<string>(DEFAULT_ALLOWED_ORIGINS);
  for (const origin of configured) {
    set.add(origin);
  }
  if (allowLocal) {
    set.add("http://localhost:5173");
    set.add("http://127.0.0.1:5173");
    set.add("http://localhost:3000");
    set.add("http://127.0.0.1:3000");
  }
  return set;
}

function isAllowedOrigin(origin: string): boolean {
  if (!origin) return false;
  try {
    const parsed = new URL(origin);
    const normalized = `${parsed.protocol}//${parsed.host}`.toLowerCase();
    return getAllowedOrigins().has(normalized);
  } catch {
    return false;
  }
}

export function getCorsHeaders(req: Request): Record<string, string> {
  const origin = req.headers.get("origin") ?? "";
  const headers: Record<string, string> = {
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers":
      "authorization, x-client-info, apikey, content-type",
    "Access-Control-Max-Age": "86400",
    "Vary": "Origin",
  };
  if (origin && isAllowedOrigin(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
  }
  return headers;
}

export function jsonResponse(
  body: unknown,
  status: number,
  corsHeaders: Record<string, string>,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}
