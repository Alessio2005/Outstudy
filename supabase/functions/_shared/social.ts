// Inloggen met Apple of Google: de ID-token controleren, en bij Apple het token intrekken bij verwijderen.
// De app stuurt een ID-token van Apple (native Sign in with Apple) of Google (OAuth met PKCE). Wij controleren
// handtekening, uitgever, doelgroep (audience), verloop en nonce zelf; er komt geen e-mailadres of naam binnen
// en we bewaren er geen: alleen de vaste, per app unieke gebruikers-ID (`sub`) van de aanbieder.
import { createRemoteJWKSet, importPKCS8, jwtVerify, SignJWT, type JWTVerifyGetKey } from "npm:jose@5.9.6";
import { ApiError, sha256Hex } from "./common.ts";

export type Provider = "apple" | "google";

export function parseProvider(value: unknown): Provider {
  if (value === "apple" || value === "google") return value;
  throw new ApiError(400, "validation_failed", "Onbekende inlogmethode.", "provider");
}

interface ProviderConfig {
  issuers: string[];
  jwksUrl: string;
  audience: () => string;
}

function env(name: string): string {
  const v = Deno.env.get(name);
  if (!v) throw new ApiError(503, "social_login_unavailable", "Inloggen met Apple of Google staat nog niet aan.");
  return v;
}

const PROVIDERS: Record<Provider, ProviderConfig> = {
  apple: {
    issuers: ["https://appleid.apple.com"],
    jwksUrl: "https://appleid.apple.com/auth/keys",
    audience: () => env("APPLE_CLIENT_ID"), // de bundle-ID van de app: nl.focusapp.focus
  },
  google: {
    issuers: ["https://accounts.google.com", "accounts.google.com"],
    jwksUrl: "https://www.googleapis.com/oauth2/v3/certs",
    audience: () => env("GOOGLE_CLIENT_ID"), // het iOS-client-ID uit Google Cloud
  },
};

const keySets = new Map<Provider, JWTVerifyGetKey>();
function keySet(provider: Provider): JWTVerifyGetKey {
  let set = keySets.get(provider);
  if (!set) {
    set = createRemoteJWKSet(new URL(PROVIDERS[provider].jwksUrl), { timeoutDuration: 5000 });
    keySets.set(provider, set);
  }
  return set;
}

/**
 * Controleert een ID-token en geeft de vaste gebruikers-ID van de aanbieder terug.
 * De app stuurt de ruwe nonce mee; de aanbieder heeft de SHA-256 (hex) daarvan in het token gezet.
 * `keys` en `audience` zijn alleen om te testen.
 */
export async function verifyIdToken(
  provider: Provider,
  idToken: unknown,
  rawNonce: unknown,
  options: { keys?: JWTVerifyGetKey; audience?: string } = {},
): Promise<string> {
  const invalid = () => new ApiError(401, "invalid_credentials", "Inloggen is niet gelukt. Probeer het opnieuw.");
  if (typeof idToken !== "string" || idToken.length < 20 || idToken.length > 3000) throw invalid();
  if (typeof rawNonce !== "string" || rawNonce.length < 16 || rawNonce.length > 128) throw invalid();
  const config = PROVIDERS[provider];
  try {
    const { payload } = await jwtVerify(idToken, options.keys ?? keySet(provider), {
      issuer: config.issuers,
      audience: options.audience ?? config.audience(),
      algorithms: ["RS256"],
      clockTolerance: 30,
    });
    if (payload.nonce !== (await sha256Hex(rawNonce))) throw invalid();
    if (typeof payload.sub !== "string" || payload.sub.length < 1 || payload.sub.length > 255) throw invalid();
    return payload.sub;
  } catch (e) {
    if (e instanceof ApiError) throw e;
    // Geen details naar buiten: een verlopen of vervalst token is voor de app gewoon "niet gelukt".
    console.error("id-token afgewezen", provider, e instanceof Error ? e.name : "fout");
    throw invalid();
  }
}

// MARK: Apple: autorisatiecode inwisselen en token intrekken (App Store-richtlijn 5.1.1(v))

function configured(): boolean {
  return ["APPLE_CLIENT_ID", "APPLE_TEAM_ID", "APPLE_KEY_ID", "APPLE_PRIVATE_KEY"].every((n) => !!Deno.env.get(n));
}

async function appleClientSecret(): Promise<string> {
  const key = await importPKCS8(env("APPLE_PRIVATE_KEY").replace(/\\n/g, "\n"), "ES256");
  return await new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: env("APPLE_KEY_ID") })
    .setIssuer(env("APPLE_TEAM_ID"))
    .setSubject(env("APPLE_CLIENT_ID"))
    .setAudience("https://appleid.apple.com")
    .setIssuedAt()
    .setExpirationTime("5m")
    .sign(key);
}

async function appleForm(path: string, params: Record<string, string>): Promise<Response> {
  const body = new URLSearchParams({
    client_id: env("APPLE_CLIENT_ID"),
    client_secret: await appleClientSecret(),
    ...params,
  });
  return await fetch(`https://appleid.apple.com/auth/${path}`, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body,
    signal: AbortSignal.timeout(8000),
  });
}

/** Wisselt de autorisatiecode van de app in voor een refresh token (nodig om het later in te trekken). */
export async function appleExchangeCode(code: unknown): Promise<string | null> {
  if (typeof code !== "string" || code.length < 10 || code.length > 512 || !configured()) return null;
  try {
    const res = await appleForm("token", { grant_type: "authorization_code", code });
    if (!res.ok) {
      console.error("apple code inwisselen mislukt", res.status);
      return null;
    }
    const data = await res.json();
    return typeof data.refresh_token === "string" ? data.refresh_token : null;
  } catch (e) {
    console.error("apple code inwisselen mislukt", e instanceof Error ? e.name : "fout");
    return null;
  }
}

/** Trekt de toegang van de app tot het Apple-account in. Faalt stil: het account is dan toch al weg. */
export async function appleRevoke(refreshToken: string | null | undefined): Promise<void> {
  if (!refreshToken || !configured()) return;
  try {
    const res = await appleForm("revoke", { token: refreshToken, token_type_hint: "refresh_token" });
    if (!res.ok) console.error("apple intrekken mislukt", res.status);
  } catch (e) {
    console.error("apple intrekken mislukt", e instanceof Error ? e.name : "fout");
  }
}
