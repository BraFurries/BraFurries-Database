# Team role → Discord role sync

Status: **official additive versioned migration, pending production application**.

Migration: `flyway/sql/versioned/V20261222_002__team_role_discord_role_sync.sql`.

## What changes

- `community_team_roles` gains two nullable columns, `discord_guild_id` and `discord_role_id`, set together or both NULL (`ck_ctr_discord_link`). The guild FK `(community_id, discord_guild_id) → community_discord(community_id, guild_id)` keeps the link inside the same Community. Several internal roles may link to the same Discord role.
- New table `community_team_discord_role_sync`: one row per Community × guild × Discord account × linked Discord role, with `desired` (0/1) and the same `sync_status` / `version` lease model as `user_temp_roles` manual grants.

No existing row changes. Every existing role stays unlinked, so nothing is synchronised until an administrator links a role.

## Responsibilities

- **BraFurries-API** (authority): validates the link (role editable by Coddy, not managed, guild of the Community), computes `desired` from current assignments, active roles, eligible membership and every `user_discord` account of the user, and marks changed rows `PENDING`. It also recomputes periodically, so changes made outside the API (membership state written by Coddy, account links, account merges) converge.
- **BraFurries-Discord / Coddy** (runtime): claims rows with a CAS on `version`, adds the Discord role when `desired=1`, removes it when `desired=0` unless an active manual temporary grant still requires it, re-checks applied rows periodically and on member join. It never changes `desired`.

## Semantics

- Rows with `desired=0` always had `desired=1` before: removing the internal role (or its link) removes the Discord role.
- Members holding the Discord role without a matching internal role never get a row and are never touched by Coddy; the API only reports them.
- Unlinking an internal role from Discord stops managing it: the API deletes rows no longer backed by any link, without removing roles.
- `user_id` is informational and uses `ON DELETE SET NULL` so it never blocks an account merge; the API rewrites it at the next recomputation.

## Compatibility and rollout

Additive. Current API and Coddy ignore the new columns and table (`ddl-auto=none`; the API entity maps explicit columns only).

1. Apply this migration and verify the CHECK, the guild FK and the new table.
2. Deploy BraFurries-API (link endpoints, recomputation, periodic sweep).
3. Deploy Coddy (reconciler and member-join re-check). Before step 3, rows stay `PENDING` without effect.
4. Deploy the Front.

Rollback of applications leaves columns and rows intact; do not drop them as a routine rollback.
