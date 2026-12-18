# Platform access invites — rollout contract

- Database owns this migration (`V20261218_001`). It is purely additive: three new tables, no change to existing tables, columns, constraints or data.
- Tables: `platform_access_invites`, `platform_access_invite_permissions`, `platform_access_invite_roles`. Writer and reader: BraFurries-API only. Discord does not read them.
- Only a SHA-256 digest of a high-entropy, single-use link token is stored. Grants are not applied by the schema; the API applies them at redemption, inside one transaction, re-validating the issuer, expiry, catalog and roles.
- Presets: platform approval, personal platform permissions (catalog FK), official Community Team roles (tenant-aware FK), Creator Studio `FREE` (`INVITE` source) or `PILOT_PRO` (`PILOT` source).
- Team role FK uses `ON DELETE CASCADE`: deleting a role removes it from invites instead of blocking role deletion. Permission catalog entries are never deleted (deactivated instead), so that FK stays `RESTRICT`.
- At redemption, if the account has no `user_community_status` row for the official Community, the API creates one as an active platform membership (`is_present=1`, `approval_required=0`, invite columns NULL) so Team roles satisfy `fk_ctra_member_same_community`. `membership_created` on the invite records this. Discord presence reconciliation only touches rows joined to `user_discord`, so Telegram/meet-only staff are not reset; if such an account later links Discord, normal Discord reconciliation applies.
- Deployment order: migration first, then API, then frontend. Older API builds ignore the new tables. Rollback of the API leaves the tables unused; never drop them once invites exist.
- Validation: static validators and disposable MariaDB. Production execution remains separately authorized.
