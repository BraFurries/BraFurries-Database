-- Expand only. Optional links from an internal Community Team role to Discord
-- roles, plus the desired/observed state that BraFurries-API computes and Coddy
-- applies. No DML, no backfill: existing roles stay unlinked (NULL) and nothing
-- is synchronised until an administrator links a Discord role.

-- 1) Discord roles linked to an internal role (zero, one or many). The guild is
--    stored with each link so a later change of the Community's Discord server
--    can never point an old role ID at a different guild; both FKs are
--    tenant-aware. The same Discord role may be linked to several internal roles.
--    Deleting an internal role (only possible without assignments) drops its links.
CREATE TABLE `community_team_role_discord_roles` (
  `community_id` INT(11) NOT NULL,
  `role_id` INT(11) NOT NULL,
  `guild_id` BIGINT(20) NOT NULL,
  `discord_role_id` BIGINT(20) NOT NULL,
  `created_by_user_id` INT(11) NULL,
  `created_at` DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`community_id`, `role_id`, `guild_id`, `discord_role_id`),
  KEY `idx_ctrdr_discord_role` (`community_id`, `guild_id`, `discord_role_id`),
  CONSTRAINT `fk_ctrdr_role_same_community` FOREIGN KEY (`community_id`, `role_id`)
    REFERENCES `community_team_roles` (`community_id`, `id`)
    ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_ctrdr_guild` FOREIGN KEY (`community_id`, `guild_id`)
    REFERENCES `community_discord` (`community_id`, `guild_id`)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `fk_ctrdr_creator` FOREIGN KEY (`created_by_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_ctrdr_snowflake` CHECK (`discord_role_id` > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 2) One row per Discord account x linked Discord role. `desired` is written only
--    by the API (aggregated over every linked internal role); Coddy only moves
--    sync_status/version/last_* through a compare-and-set lease, as in
--    user_temp_roles. Rows with desired=0 always had desired=1 before: removing
--    the internal role removes the Discord role; members that hold the Discord
--    role without any internal role never get a row and are never touched.
--    `user_id` is informational (owner at the last recomputation).
CREATE TABLE `community_team_discord_role_sync` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `community_id` INT(11) NOT NULL,
  `guild_id` BIGINT(20) NOT NULL,
  `discord_user_id` BIGINT(20) NOT NULL,
  `discord_role_id` BIGINT(20) NOT NULL,
  `user_id` INT(11) NULL,
  `desired` TINYINT(1) NOT NULL,
  `sync_status` VARCHAR(12) NOT NULL DEFAULT 'PENDING',
  `last_error_code` VARCHAR(64) NULL,
  `version` BIGINT(20) UNSIGNED NOT NULL DEFAULT 0,
  `created_at` DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  `updated_at` DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
    ON UPDATE CURRENT_TIMESTAMP(6),
  `last_checked_at` DATETIME(6) NULL,
  `applied_at` DATETIME(6) NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_ctdrs_target` (`community_id`, `guild_id`, `discord_user_id`, `discord_role_id`),
  KEY `idx_ctdrs_reconcile` (`sync_status`, `updated_at`, `id`),
  KEY `idx_ctdrs_member` (`guild_id`, `discord_user_id`),
  KEY `idx_ctdrs_user` (`community_id`, `user_id`),
  KEY `idx_ctdrs_role` (`community_id`, `guild_id`, `discord_role_id`, `desired`),
  CONSTRAINT `fk_ctdrs_guild` FOREIGN KEY (`community_id`, `guild_id`)
    REFERENCES `community_discord` (`community_id`, `guild_id`)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `fk_ctdrs_user` FOREIGN KEY (`user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_ctdrs_desired` CHECK (`desired` IN (0, 1)),
  CONSTRAINT `ck_ctdrs_sync` CHECK (`sync_status` IN ('PENDING','PROCESSING','APPLIED','FAILED')),
  CONSTRAINT `ck_ctdrs_snowflakes` CHECK (`discord_user_id` > 0 AND `discord_role_id` > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
