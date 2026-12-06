// POST /functions/v1/register
// Body: { username, password, isAtLeast16: true, acceptedPrivacyVersion }
// 201: { userId, username, loginEmail } -> app logt daarna zelf in met signInWithPassword(loginEmail, password).
//
// Waarom een Edge Function: openbare signups staan uit (anders kan iedereen accounts zonder gebruikersnaam,
// leeftijdsbevestiging of wachtwoordcontrole maken). Alleen deze functie mag accounts aanmaken, met de
// service-role-sleutel die nooit in de app zit. Het wachtwoord hasht Supabase Auth zelf.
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
} from "../_shared/common.ts";
import { passwordProblem } from "../_shared/passwords.ts";

const USERNAME_MESSAGES: Record<string, [number, string]> = {
  validation_failed: [400, "Gebruik 3 tot 20 tekens: kleine letters, cijfers, _ en punt (niet aan het begin of eind)."],
  username_not_allowed: [422, "Deze gebruikersnaam is niet toegestaan. Kies een andere."],
  username_taken: [409, "Deze gebruikersnaam is al bezet."],
};

Deno.serve(async (req) => {
  try {
    const body = await readBody(req, ["username", "password", "isAtLeast16", "acceptedPrivacyVersion"]);
    const admin = adminClient();

    await hitRateLimit(admin, "register:" + (await sha256Hex(clientIp(req))), 10, 3600);
    // Vangnet: het IP komt uit X-Forwarded-For en dat kan een client zelf invullen. Een plafond voor het hele
    // project voorkomt dat iemand met wisselende nep-IP's onbeperkt accounts aanmaakt (security-test S-5).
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

    const pwProblem = passwordProblem(body.password, username);
    if (pwProblem) throw new ApiError(400, "validation_failed", pwProblem, "password");

    const userId = crypto.randomUUID();
    const { error } = await admin.auth.admin.createUser({
      id: userId,
      email: loginEmail(userId),
      password: body.password as string,
      email_confirm: true,
      app_metadata: { username, accepted_privacy_version: privacy, age_confirmed: true },
    });
    if (error) {
      await check(); // naam net door iemand anders genomen?
      if (error.code === "weak_password") {
        throw new ApiError(400, "validation_failed", "Kies een sterker wachtwoord.", "password");
      }
      throw error;
    }
    return json(201, { userId, username, loginEmail: loginEmail(userId) });
  } catch (e) {
    return errorResponse(e);
  }
});
