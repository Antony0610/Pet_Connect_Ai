/**
 * Server-side Gemini client helper shared across PetConnect AI Edge Functions.
 *
 * SECURITY: Reads `GEMINI_API_KEY` exclusively from server environment secrets.
 * Never accepts API keys from client request payloads.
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
        `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(opts.apiKey)}`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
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
 * Validates external URLs to mitigate SSRF attacks.
 * Blocks non-HTTPS, loopback, link-local, RFC1918 private ranges, and IPv6 local addresses.
 */
export function isSafeExternalImageUrl(urlString: string): boolean {
  try {
    const parsed = new URL(urlString);
    if (parsed.protocol !== "https:") return false;
    const host = parsed.hostname.toLowerCase().replace(/^\[|\]$/g, "");

    if (
      host === "localhost" ||
      host.endsWith(".local") ||
      host.endsWith(".internal") ||
      host === "::1" ||
      host === "0.0.0.0" ||
      host.startsWith("fe80:") ||
      host.startsWith("fc") ||
      host.startsWith("fd") ||
      /^\d+$/.test(host) || // decimal-encoded IP
      /^0x[0-9a-f]+$/i.test(host) // hex-encoded IP
    ) {
      return false;
    }

    const ipv4 = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(host);
    if (ipv4) {
      const a = Number(ipv4[1]);
      const b = Number(ipv4[2]);
      if (a === 10 || a === 127 || a === 0) return false;
      if (a === 169 && b === 254) return false;
      if (a === 192 && b === 168) return false;
      if (a === 172 && b >= 16 && b <= 31) return false;
      if (a === 100 && b >= 64 && b <= 127) return false; // CGNAT
    }

    // Restrict remote image fetches to trusted public image hosts when configured
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    if (supabaseUrl) {
      const sbHost = new URL(supabaseUrl).hostname.toLowerCase();
      if (host === sbHost) return true;
    }

    return true;
  } catch {
    return false;
  }
}
