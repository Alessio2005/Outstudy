// POST /functions/v1/social-login
// Body: { provider: "apple"|"google", idToken, nonce, authorizationCode?, username?, isAtLeast16?, acceptedPrivacyVersion? }
// 200: { access_token, refresh_token, user: { id } } -> de app bewaart de sessie net als na een wachtwoord-login.
// 404 signup_required: dit Apple- of Google-account is nog niet gekoppeld; stuur dezelfde aanvraag opnieuw met
//     username, isAtLeast16 en acceptedPrivacyVersion om een account te maken (zelfde regels als `register`).
//
// Waarom een Edge Function en niet Supabase's eigen ID-token-login: openbare signups staan uit en elk account
// heeft een gebruikersnaam, leeftijdsbevestiging en privacyversie nodig (zie `register`). Deze functie controleert
// het ID-token zelf, maakt het account met de service-role-sleutel en geeft daarna een gewone Supabase-sessie.
// Er komen geen e-mailadres of naam binnen en er wordt niets daarvan bewaard.
import {
  adminClient,
  ApiError,
  clientIp,
  errorResponse,
  hitRateLimit,
  json,
  loginEmail,
  readBody,
  sha256Hex,
  verifierClient,
} from "../_shared/common.ts";
import { appleExchangeCode, parseProvider, verifyIdToken } from "../_shared/social.ts";

const USERNAME_MESSAGES: Record<string, [number, string]> = {
  validation_failed: [400, "Gebruik 3 tot 20 tekens: kleine letters, cijfers, _ en punt (niet aan het begin of eind)."],
  username_not_allowed: [422, "Deze gebruikersnaam is niet toegestaan. Kies een andere."],
  username_taken: [409, "Deze gebruikersnaam is al bezet."],
};

Deno.serve(async (req) => {
  try {
    const body = await readBody(req, [
      "provider", "idToken", "nonce", "authorizationCode", "username", "isAtLeast16", "acceptedPrivacyVersion",
    ]);
    const admin = adminClient();
    const provider = parseProvider(body.provider);

    await hitRateLimit(admin, "social_login:" + (await sha256Hex(clientIp(req))), 60, 3600);
    await hitRateLimit(admin, "social_login:global", 2000, 3600);

    const subject = await verifyIdToken(provider, body.idToken, body.nonce);

    const { data: found, error: findError } = await admin.rpc("svc_social_user", {
      p_provider: provider,
      p_subject: subject,
    });
    if (findError) throw findError;
    let userId = found as string | null;

    if (!userId) {
      if (body.username === undefined) {
        throw new ApiError(404, "signup_required", "Kies een gebruikersnaam om een account te maken.");
      }
      userId = await createAccount(admin, req, provider, subject, body);
    } else if (provider === "apple" && body.authorizationCode !== undefined) {
      // Bij elke Apple-login het intrekbare token verversen; mislukt dat, dan blijft het oude staan.
      const token = await appleExchangeCode(body.authorizationCode);
      if (token) await admin.rpc("svc_social_set_apple_token", { p_user: userId, p_token: token });
    }

    return json(200, await startSession(admin, userId));
  } catch (e) {
    return errorResponse(e);
  }
});

async function createAccount(
  admin: ReturnType<typeof adminClient>,
  req: Request,
  provider: "apple" | "google",
  subject: string,
  body: Record<string, unknown>,
): Promise<string> {
  // Zelfde plafonds als `register`: samen maximaal 10 nieuwe accounts per uur per IP en 200 per uur in totaal.
  await hitRateLimit(admin, "register:" + (await sha256Hex(clientIp(req))), 10, 3600);
  await hitRateLimit(admin, "register:global", 200, 3600);

  if (body.isAtLeast16 !== true) {
    throw new ApiError(400, "age_requirement", "Voor een account moet je minimaal 16 jaar zijn.", "isAtLeast16");
  }
  const privacy = body.acceptedPrivacyVersion;
  if (typeof privacy !== "string" || privacy.length < 1 || privacy.length > 20) {
    throw new ApiError(400, "validation_failed", "acceptedPrivacyVersion ontbreekt.", "acceptedPrivacyVersion");
  }
  if (typeof body.username !== "string") {
    throw new ApiError(400, "validation_failed", USERNAME_MESSAGES.validation_failed[1], "username");
  }
  const username = body.username.trim().toLowerCase();

  const check = async () => {
    const { data, error } = await admin.rpc("svc_registration_check", { p_username: username });
    if (error) throw error;
    if (data) {
      const [status, message] = USERNAME_MESSAGES[data as string] ?? [400, "Ongeldige gebruikersnaam."];
      throw new ApiError(status, data as string, message, "username");
    }
  };
  await check();

  const userId = crypto.randomUUID();
  const { error } = await admin.auth.admin.createUser({
    id: userId,
    email: loginEmail(userId),
    email_confirm: true, // geen wachtwoord: inloggen kan alleen via Apple of Google
    app_metadata: { username, accepted_privacy_version: privacy, age_confirmed: true, sign_in_method: provider },
  });
  if (error) {
    await check(); // naam net door iemand anders genomen?
    throw error;
  }

  const appleToken = provider === "apple" ? await appleExchangeCode(body.authorizationCode) : null;
  const { error: linkError } = await admin.rpc("svc_social_link", {
    p_provider: provider,
    p_subject: subject,
    p_user: userId,
    p_apple_token: appleToken,
  });
  if (linkError) {
    // Bijvoorbeeld twee gelijktijdige aanmeldingen met hetzelfde Apple-account: het nieuwe account weer weg.
    await admin.auth.admin.deleteUser(userId, false);
    throw linkError;
  }
  return userId;
}

/** Maakt een gewone Supabase-sessie voor dit account, zonder wachtwoord: eenmalige token-hash, direct ingewisseld. */
async function startSession(admin: ReturnType<typeof adminClient>, userId: string) {
  const { data: link, error: linkError } = await admin.auth.admin.generateLink({
    type: "magiclink",
    email: loginEmail(userId),
  });
  const hash = link?.properties?.hashed_token;
  if (linkError || !hash) throw linkError ?? new Error("geen inlogtoken");
  const client = verifierClient();
  const { data, error } = await client.auth.verifyOtp({ token_hash: hash, type: "email" });
  if (error || !data.session || data.user?.id !== userId) {
    if (error?.code === "user_banned") {
      throw new ApiError(403, "account_unavailable", "Dit account is geblokkeerd door de beheerder.");
    }
    throw error ?? new Error("geen sessie");
  }
  return { access_token: data.session.access_token, refresh_token: data.session.refresh_token, user: { id: userId } };
}
