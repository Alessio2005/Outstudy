// POST /functions/v1/delete-account   (Authorization: Bearer <access token>)
// Body: { password }
// 204. Verwijdert de gebruiker hard uit Supabase Auth; via ON DELETE CASCADE verdwijnen profiel, instellingen,
// cijfers, vriendschappen, verzoeken, blokkades, uitnodiging en meldingen óver dit account. Meldingen die dit
// account zelf deed blijven geanonimiseerd (reporter_id = null) voor de moderatie.
import {
  adminClient,
  errorResponse,
  hitRateLimit,
  readBody,
  requireUser,
  verifyPassword,
} from "../_shared/common.ts";

Deno.serve(async (req) => {
  try {
    const body = await readBody(req, ["password"]);
    const admin = adminClient();
    const { user, jwt } = await requireUser(req, admin);
    await hitRateLimit(admin, "delete_account:" + user.id, 10, 3600);

    await verifyPassword(user.id, body.password);

    await admin.auth.admin.signOut(jwt, "global");
    const { error } = await admin.auth.admin.deleteUser(user.id, false);
    if (error) throw error;
    return new Response(null, { status: 204, headers: { "Cache-Control": "no-store" } });
  } catch (e) {
    return errorResponse(e);
  }
});
