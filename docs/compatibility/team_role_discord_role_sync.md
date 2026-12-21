# Team role → Discord role sync

Status: **official additive versioned migration, pending production application**.

Migrations: `flyway/sql/versioned/V20261222_002__team_role_discord_role_sync.sql` (tables) and `V20261222_003__team_role_discord_sensitive_links.sql` (explicit confirmation of sensitive Discord roles).

## What changes

- New table `community_team_role_discord_roles`: zero or more Discord roles linked to each internal role. The FKs `(community_id, role_id) → community_team_roles` (`ON DELETE CASCADE`) and `(community_id, guild_id) → community_discord` keep every link inside the same Community. The same Discord role may be linked to several internal roles. A link to a Discord role with administrative permissions carries `is_sensitive=1` plus who confirmed it and when.
- New table `community_team_discord_role_sync`: one row per Community × guild × Discord account × linked Discord role, with `desired` (0/1) and the same `sync_status` / `version` lease model as `user_temp_roles` manual grants.

No existing table, column or row changes. Every existing role stays unlinked, so nothing is synchronised until an administrator links a role.

## Responsibilities

- **BraFurries-API** (authority): validates the link (role editable by Coddy, not managed, guild of the Community; a sensitive role only by a Community admin or the owner, with explicit confirmation), requires an admin or the owner to assign or remove members of a role with a sensitive link, computes `desired` from current assignments, active roles, eligible membership and every `user_discord` account of the user, and marks changed rows `PENDING`. It also recomputes periodically, so changes made outside the API (membership state written by Coddy, account links, account merges) converge.
- **BraFurries-Discord / Coddy** (runtime): never grants a Discord role with administrative permissions unless a `is_sensitive=1` link for it exists (re-checked live, so a role edited on Discord after linking is refused); claims rows with a CAS on `version`, adds the Discord role when `desired=1`, removes it when `desired=0` unless an active manual temporary grant still requires it, re-checks applied rows periodically and on member join. It never changes `desired`.

## Semantics

- Rows with `desired=0` always had `desired=1` before: removing the internal role from a member removes the Discord role, unless another of the member's internal roles is linked to it.
- Members holding the Discord role without a matching internal role never get a row and are never touched by Coddy; the API only reports them.
- Unlinking an internal role from Discord stops managing it: the API deletes rows no longer backed by any link, without removing roles.
- Only the member's own Discord account receives roles; identity-linked users never do. A user with more than one legacy `user_discord` row receives nothing until the ambiguity is resolved.
- `user_id` is informational and uses `ON DELETE SET NULL` so it never blocks an account merge; the API rewrites it at the next recomputation.

## Compatibility and rollout

Additive. Current API and Coddy ignore the new tables.

1. Apply both migrations (002, then 003) and verify the CHECKs, the tenant-aware FKs and the new tables.
2. Deploy BraFurries-API (link endpoints, recomputation, periodic sweep).
3. Deploy Coddy (reconciler and member-join re-check). Before step 3, rows stay `PENDING` without effect.
4. Deploy the Front.

Rollback of applications leaves tables and rows intact; do not drop them as a routine rollback.
