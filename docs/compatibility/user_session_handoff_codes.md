# user_session_handoff_codes

Migration: `V20261222_004__user_session_handoff_codes.sql` (expand only, no DML).

## Purpose

Lets a signed-in BraFurries session open an independent session on another
first-party origin (initially `https://coddy.brafurries.com.br`) without a new
login. The API issues a one-time code to the authenticated session, the browser
carries it to the target origin, and the target exchanges it for its own
access/refresh tokens.

## Guarantees

- Only `SHA-256(code)` is stored (`code_hash`, unique).
- Bound to `target_origin` and to a PKCE S256 `code_challenge`; the verifier
  stays on the target origin, so an intercepted or injected code is useless.
- Short TTL (about one minute) and single use: consumption is a conditional
  `UPDATE ... WHERE consumed_at IS NULL AND expires_at > now`.
- `issued_auth_version` must still equal `users.auth_version` at exchange.
- Times are written in UTC by the API.

## Compatibility

New table only. Older API versions never read it. Rollback = stop using the
endpoints; the table can stay. Expired rows are disposable.
