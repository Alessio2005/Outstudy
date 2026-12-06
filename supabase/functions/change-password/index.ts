// POST /functions/v1/change-password   (Authorization: Bearer <access token>)
// Body: { currentPassword, newPassword }
// 200: { status: "changed" }. Alle sessies (ook deze) worden beëindigd; de app logt opnieuw in met het nieuwe wachtwoord.
import {
  adminClient,
  ApiError,
  errorResponse,
  hitRateLimit,
  json,
  readBody,
  requireUser,
  verifyPassword,
} from "../_shared/common.ts";
import { passwordProblem } from "../_shared/passwords.ts";

Deno.serve(async (req) => {
  try {
    const body = await readBody(req, ["currentPassword", "newPassword"]);
    const admin = adminClient();
    const { user, jwt } = await requireUser(req, admin);
    await hitRateLimit(admin, "password_change:" + user.id, 10, 3600);

    await verifyPassword(user.id, body.currentPassword);

    const { data: profile } = await admin.from("profiles").select("username").eq("id", user.id).single();
    const problem = passwordProblem(body.newPassword, profile?.username);
    if (problem) throw new ApiError(400, "validation_failed", problem, "newPassword");

    const { error } = await admin.auth.admin.updateUserById(user.id, { password: body.newPassword as string });
    if (error) throw error;
    await admin.auth.admin.signOut(jwt, "global");
    return json(200, { status: "changed" });
  } catch (e) {
    return errorResponse(e);
  }
});
