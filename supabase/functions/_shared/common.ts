// Gedeelde hulpcode voor de FocusBlok Edge Functions.
// De service-role-sleutel bestaat alleen hier (server-side, door Supabase als env gezet), nooit in de app.
import { createClient, type SupabaseClient, type User } from "npm:@supabase/supabase-js@2.120.0";
import { COMMON_PASSWORDS } from "./common_passwords.ts";

export const LOGIN_DOMAIN = "users.focusblok.invalid";
const MAX_BODY = 4096;

export class ApiError extends Error {
  constructor(
    public status: number,
    public code: string,
    message: string,
    public field?: string,
    public headers: Record<string, string> = {},
  ) {
    super(message);
  }
}

export function json(status: number, body: unknown, headers: Record<string, string> = {}): Response {
  return new Response(body === null ? null : JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store", ...headers },
  });
}

export function errorResponse(e: unknown): Response {
  if (e instanceof ApiError) {
    const body: Record<string, string> = { code: e.code, message: e.message };
    if (e.field) body.field = e.field;
    return json(e.status, body, e.headers);
  }
  console.error("onverwachte fout", e instanceof Error ? e.message : e);
  return json(500, { code: "server_error", message: "Er ging iets mis. Probeer het later opnieuw." });
}

/** Leest een JSON-object met alleen de toegestane sleutels. */
export async function readBody(req: Request, allowed: string[]): Promise<Record<string, unknown>> {
  if (req.method !== "POST") throw new ApiError(405, "method_not_allowed", "Gebruik POST.");
  const text = await req.text();
  if (text.length > MAX_BODY) throw new ApiError(413, "payload_too_large", "Het verzoek is te groot.");
  let body: unknown;
  try {
    body = JSON.parse(text);
  } catch {
    throw new ApiError(400, "validation_failed", "Ongeldige JSON.");
  }
  if (typeof body !== "object" || body === null || Array.isArray(body)) {
    throw new ApiError(400, "validation_failed", "Verwacht een JSON-object.");
  }
  for (const key of Object.keys(body)) {
    if (!allowed.includes(key)) throw new ApiError(400, "validation_failed", `Onbekend veld: ${key}`, key);
  }
  return body as Record<string, unknown>;
}

function env(...names: string[]): string {
  for (const n of names) {
    const v = Deno.env.get(n);
    if (v) return v;
  }
  throw new Error(`omgevingsvariabele ontbreekt: ${names.join(" of ")}`);
}

const clientOptions = { auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false } };

export function adminClient(): SupabaseClient {
  return createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"), clientOptions);
}

/** Losse client zonder opgeslagen sessie, alleen om een wachtwoord te controleren. */
function verifierClient(): SupabaseClient {
  return createClient(env("SUPABASE_URL"), env("SUPABASE_ANON_KEY", "SUPABASE_SERVICE_ROLE_KEY"), clientOptions);
}

export function loginEmail(userId: string): string {
  return `${userId}@${LOGIN_DOMAIN}`;
}

/** Controleert het access token bij de Auth-server (dus ook of de sessie nog bestaat). */
export async function requireUser(req: Request, admin: SupabaseClient): Promise<{ user: User; jwt: string }> {
  const header = req.headers.get("Authorization") ?? "";
  const jwt = header.startsWith("Bearer ") ? header.slice(7) : "";
  if (!jwt) throw new ApiError(401, "unauthorized", "Log opnieuw in.");
  const { data, error } = await admin.auth.getUser(jwt);
  if (error || !data.user) throw new ApiError(401, "unauthorized", "Log opnieuw in.");
  return { user: data.user, jwt };
}

/** Controleert het huidige wachtwoord via Supabase Auth zelf; de tijdelijke sessie wordt meteen weer gesloten. */
export async function verifyPassword(userId: string, password: unknown): Promise<void> {
  if (typeof password !== "string" || password.length === 0 || password.length > 128) {
    throw new ApiError(401, "invalid_credentials", "Wachtwoord klopt niet.");
  }
  const client = verifierClient();
  const { data, error } = await client.auth.signInWithPassword({ email: loginEmail(userId), password });
  if (error || !data.session || data.user?.id !== userId) {
    if (error?.status === 429) throw new ApiError(429, "rate_limited", "Even rustig aan. Probeer het later opnieuw.");
    throw new ApiError(401, "invalid_credentials", "Wachtwoord klopt niet.");
  }
  await client.auth.signOut({ scope: "local" });
}

export async function hitRateLimit(admin: SupabaseClient, key: string, max: number, windowSeconds: number) {
  const { data, error } = await admin.rpc("svc_hit_rate_limit", {
    p_key: key,
    p_max: max,
    p_window_seconds: windowSeconds,
  });
  if (error) throw error;
  if (data !== true) {
    throw new ApiError(429, "rate_limited", "Even rustig aan. Probeer het later opnieuw.", undefined, {
      "Retry-After": String(windowSeconds),
    });
  }
}

export function clientIp(req: Request): string {
  // cf-connecting-ip zet Cloudflare (voor Supabase) zelf en overschrijft wat de client stuurt; de eerste waarde in
  // X-Forwarded-For kan de client wél zelf kiezen. Daarom cf-connecting-ip eerst (security-test S-5).
  const fwd = req.headers.get("cf-connecting-ip") ?? req.headers.get("x-forwarded-for") ?? "";
  return fwd.split(",")[0].trim() || "onbekend";
}

export async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

/** Wachtwoordregels (NIST 800-63B): 12-128 tekens, geen samenstellingseisen, geen bekende/simpele wachtwoorden. */
export function passwordProblem(password: unknown, username?: string): string | null {
  if (typeof password !== "string") return "Kies een wachtwoord van minimaal 12 tekens.";
  const length = [...password].length;
  if (length < 12) return "Kies een wachtwoord van minimaal 12 tekens.";
  if (length > 128) return "Een wachtwoord mag maximaal 128 tekens zijn.";
  const lowered = password.toLowerCase();
  if (COMMON_PASSWORDS.has(lowered) || new Set(lowered).size < 4) {
    return "Dit wachtwoord is te makkelijk te raden. Kies iets anders.";
  }
  if (username && lowered.includes(username.toLowerCase())) return "Je wachtwoord mag je gebruikersnaam niet bevatten.";
  return null;
}
