/**
 * Server-side Gemini client helper shared across PetConnect AI Edge Functions.
 *
 * SECURITY:
 * - Reads `GEMINI_API_KEY` exclusively from server environment secrets.
 * - Transmits key via `x-goog-api-key` header (never in URL query strings).
 * - Enforces a strict allowlist on remote image fetches to prevent SSRF.
 */
const DEFAULT_MODEL_CASCADE = [
  "gemini-2.5-flash",
  "gemini-2.5-flash-lite",
  "gemini-2.0-flash",
];

export function getGeminiApiKey(): string {
  return (Deno.env.get("GEMINI_API_KEY") ?? "").trim();
}

export function getModelCascade(preferred?: unknown): string[] {
  const envCascade = (Deno.env.get("GEMINI_MODEL_CASCADE") ?? "")
    .split(",")
    .map((m) => m.trim())
    .filter((m) => m.length > 0 && /^[a-z0-9.-]+$/i.test(m));

  const base = envCascade.length > 0 ? envCascade : DEFAULT_MODEL_CASCADE;
  const requested = typeof preferred === "string" ? preferred.trim() : "";

  if (requested && base.includes(requested)) {
    return [requested, ...base.filter((m) => m !== requested)];
  }
  return base;
}

export function wrapUntrusted(label: string, text: string): string {
  const sanitized = text.replace(/<\/?user_data[^>]*>/gi, "");
  return `<user_data label="${label}">\n${sanitized}\n</user_data>`;
}

export interface GeminiCallOptions {
  apiKey: string;
  systemPrompt?: string;
  contents: Array<Record<string, unknown>>;
  generationConfig?: Record<string, unknown>;
  preferredModel?: unknown;
  timeoutMs?: number;
}

export interface GeminiCallResult {
  text: string | null;
  model: string | null;
  error?: string;
}

export async function callGeminiCascade(
  opts: GeminiCallOptions,
): Promise<GeminiCallResult> {
  if (!opts.apiKey) {
    return {
      text: null,
      model: null,
      error: "GEMINI_API_KEY is not configured on the server.",
    };
  }

  const models = getModelCascade(opts.preferredModel);
  const timeoutMs = opts.timeoutMs ?? 12_000;
  let lastError = "All configured AI models failed.";

  for (const model of models) {
    try {
      const payload: Record<string, unknown> = {
        contents: opts.contents,
        generationConfig: opts.generationConfig ?? { temperature: 0.4 },
      };
      if (opts.systemPrompt) {
        payload.system_instruction = {
          parts: [{ text: opts.systemPrompt }],
        };
      }

      const response = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "x-goog-api-key": opts.apiKey,
          },
          signal: AbortSignal.timeout(timeoutMs),
          body: JSON.stringify(payload),
        },
      );

      if (!response.ok) {
        lastError = `Model ${model} returned HTTP ${response.status}.`;
        continue;
      }

      const data = await response.json();
      const parts = data?.candidates?.[0]?.content?.parts;
      if (Array.isArray(parts)) {
        const text = parts
          .filter(
            (p: Record<string, unknown>) =>
              typeof p?.text === "string" && p?.thought !== true,
          )
          .map((p: Record<string, unknown>) => p.text as string)
          .join("")
          .trim();

        if (text.length > 0) {
          return { text, model };
        }
      }
      lastError = `Model ${model} returned an empty response.`;
    } catch (err) {
      lastError =
        err instanceof Error ? `${model}: ${err.message}` : `${model} failed.`;
    }
  }

  return { text: null, model: null, error: lastError };
}

/**
 * Strict allowlist URL validator to mitigate SSRF attacks.
 * Blocks non-HTTPS, IP literals (including IPv6-mapped IPv4), loopback,
 * link-local, RFC1918 ranges, and any host not matching `SUPABASE_URL` or
 * explicit `ALLOWED_IMAGE_HOSTS`.
 */
export function isSafeExternalImageUrl(urlString: string): boolean {
  try {
    const parsed = new URL(urlString);
    if (parsed.protocol !== "https:") return false;
    if (parsed.username || parsed.password) return false;

    const host = parsed.hostname.toLowerCase().replace(/^\[|\]$/g, "");

    // Block all IPv4/IPv6/numeric literals (incl. ::ffff:127.0.0.1, decimal/hex IPs)
    if (
      host === "localhost" ||
      host.endsWith(".local") ||
      host.endsWith(".internal") ||
      host.includes(":") ||
      /^\d+(\.\d+)*$/.test(host) ||
      /^0x[0-9a-f]+$/i.test(host)
    ) {
      return false;
    }

    const allowedHosts = new Set<string>();
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    if (supabaseUrl) {
      allowedHosts.add(new URL(supabaseUrl).hostname.toLowerCase());
    }
    const extraHosts = (Deno.env.get("ALLOWED_IMAGE_HOSTS") ?? "")
      .split(",")
      .map((h) => h.trim().toLowerCase())
      .filter(Boolean);
    for (const h of extraHosts) {
      allowedHosts.add(h);
    }

    return allowedHosts.has(host);
  } catch {
    return false;
  }
}

/**
 * Reads a fetch Response body up to `maxBytes`, aborting early if exceeded
 * to prevent memory-exhaustion DoS.
 */
export async function readBodyWithLimit(
  response: Response,
  maxBytes: number,
): Promise<Uint8Array | null> {
  const declared = Number(response.headers.get("content-length") ?? "0");
  if (Number.isFinite(declared) && declared > maxBytes) {
    await response.body?.cancel();
    return null;
  }
  if (!response.body) return null;

  const reader = response.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;

  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > maxBytes) {
      await reader.cancel();
      return null;
    }
    chunks.push(value);
  }

  const out = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    out.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return out;
}
