# coddy_command_incidents

Migration: `V20261222_007__coddy_command_incidents.sql` (expand only, no DML).
Issue: BraFurries-API#126 (V1 history, V2 resolution and opt-in notification).

## Lifecycle

1. **Coddy** inserts one row per failed command invocation (`INSERT IGNORE` on
   `invocation_kind + invocation_id`), resolving `community_id` from
   `community_discord`. Failure to write never blocks the reply to the user.
2. **API** lists incidents per Community (grouped by `error_fingerprint`),
   marks them `RESOLVED`/`IGNORED` and may request a notification:
   `notification_status = PENDING` with the staff message. `RESOLVED` never
   implies notified.
3. **Coddy** claims `PENDING` rows (`SENDING`, `version` CAS), sends one DM and
   records `SENT` (`notified_at`) or `FAILED` (`notification_error`, e.g.
   `DM_CLOSED`, `USER_NOT_FOUND`). No automatic DMs.

## Privacy

No command arguments, tokens or tracebacks. `error_summary` is at most 300
characters with long numbers and e-mail addresses masked. Snowflakes are kept
so staff can identify the affected person within their own Community.
Retention: about 90 days (Coddy prunes).

## Compatibility

New table only; older API/Coddy ignore it. Rollback = stop writing.
