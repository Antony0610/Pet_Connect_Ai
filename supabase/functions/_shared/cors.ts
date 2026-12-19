/**
 * Strict CORS allowlist helper shared across Supabase Edge Functions.
 *
 * Avoids substring matching (`origin.includes("petconnect")`) which can be
 * spoofed by domains such as `https://evil-petconnect.com`.
 */
const ALLOWED_EXACT_HOSTS = new Set<string>([
  "petconnectai.vercel.app",
  "petconnect-ai.vercel.app",
  "localhost",
  "127.0.0.1",
]);

function isAllowedOrigin(origin: string): boolean {
  if (!origin) return true; // Non-browser clients (mobile SDK / server-to-server)
  try {
    const parsed = new URL(origin);
    if (parsed.protocol !== "https:" && parsed.protocol !== "http:") {
      return false;
    }
    const host = parsed.hostname.toLowerCase();
    if (ALLOWED_EXACT_HOSTS.has(host)) {
      return true;
    }
    // Allow explicit PetConnect Vercel preview deployments only
    return (
      parsed.protocol === "https:" &&
      /^petconnect(-ai)?(-[a-z0-9-]+)?\.vercel\.app$/.test(host)
    );
  } catch {
    return false;
  }
}

export function getCorsHeaders(req: Request): Record<string, string> {
  const origin = req.headers.get("origin") ?? "";
  const allowed = isAllowedOrigin(origin);
  return {
    "Access-Control-Allow-Origin": allowed ? (origin || "*") : "null",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers":
      "authorization, x-client-info, apikey, content-type",
    "Access-Control-Max-Age": "86400",
    "Vary": "Origin",
  };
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
