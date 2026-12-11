// POST /functions/v1/delete-account   (Authorization: Bearer <access token>)
// Body: { password }  of, voor een account dat met Apple of Google is gemaakt: { provider, idToken, nonce }
// (een vers ID-token van dezelfde aanbieder, zodat een gestolen sessie een account niet kan wissen).
// 204. Verwijdert de gebruiker hard uit Supabase Auth; via ON DELETE CASCADE verdwijnen profiel, instellingen,
// cijfers, vriendschappen, verzoeken, blokkades, uitnodiging en meldingen óver dit account. Meldingen die dit
// account zelf deed blijven geanonimiseerd (reporter_id = null) voor de moderatie.
// Bij Apple trekken we daarna de toegang van de app tot het Apple-account in (richtlijn 5.1.1(v)).
import {
  adminClient,
  ApiError,
  errorResponse,
  hitRateLimit,
  readBody,
  requireUser,
  verifyPassword,
} from "../_shared/common.ts";
import { appleRevoke, parseProvider, verifyIdToken } from "../_shared/social.ts";

Deno.serve(async (req) => {
  try {
    const body = await readBody(req, ["password", "provider", "idToken", "nonce"]);
    const admin = adminClient();
    const { user, jwt } = await requireUser(req, admin);
    await hitRateLimit(admin, "delete_account:" + user.id, 10, 3600);

    const { data: identity, error: identityError } = await admin.rpc("svc_social_get", { p_user: user.id });
    if (identityError) throw identityError;
    const social = identity as { provider: string; subject: string; appleRefreshToken: string | null } | null;

    if (social) {
      const provider = parseProvider(body.provider);
      const subject = await verifyIdToken(provider, body.idToken, body.nonce);
      if (provider !== social.provider || subject !== social.subject) {
        throw new ApiError(401, "invalid_credentials", "Dit is niet het account waarmee je bent ingelogd.");
      }
    } else {
      await verifyPassword(user.id, body.password);
    }

    await admin.auth.admin.signOut(jwt, "global");
    const { error } = await admin.auth.admin.deleteUser(user.id, false);
    if (error) throw error;
    if (social?.provider === "apple") await appleRevoke(social.appleRefreshToken);
    return new Response(null, { status: 204, headers: { "Cache-Control": "no-store" } });
  } catch (e) {
    return errorResponse(e);
  }
});
