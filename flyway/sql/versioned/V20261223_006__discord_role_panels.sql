-- Role panels: messages with buttons or a select menu where members pick roles.
-- Expand only: two new empty tables, nothing existing changes.
--
-- Control plane: the API writes panels/options and bumps desired_revision.
-- Runtime: Coddy publishes or edits the Discord message, stores message_id and
-- applied_revision (same model as partner_discord_publications), and handles
-- clicks reading the panel fresh from here. A removed panel keeps its row
-- (deleted_at) until Coddy deletes the message; nothing else is touched in Discord.
--
-- Times are UTC and always written explicitly by the API/Coddy (no DB-clock
-- defaults), following the user_temp_roles standardization of V20261223_003/004.
CREATE TABLE `discord_role_panels` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `community_id` INT(11) NOT NULL,
  `guild_id` BIGINT(20) NOT NULL,
  `channel_id` BIGINT(20) NOT NULL,
  `message_id` BIGINT(20) NULL DEFAULT NULL,
  `title` VARCHAR(100) NOT NULL,
  `description` VARCHAR(1000) NULL DEFAULT NULL,
  `style` VARCHAR(8) NOT NULL DEFAULT 'BUTTONS',
  -- NULL = any number of roles; 1 = only one (picking another swaps); N = up to N.
  `max_choices` SMALLINT(6) NULL DEFAULT NULL,
  `required_role_id` BIGINT(20) NULL DEFAULT NULL,
  `required_role_name` VARCHAR(100) NULL DEFAULT NULL,
  `required_min_level` INT(11) NULL DEFAULT NULL,
  `desired_revision` BIGINT(20) NOT NULL DEFAULT 1,
  `applied_revision` BIGINT(20) NOT NULL DEFAULT 0,
  `last_sync_error` VARCHAR(255) NULL DEFAULT NULL,
  `last_synced_at` DATETIME(6) NULL DEFAULT NULL,
  `created_by_user_id` INT(11) NULL DEFAULT NULL,
  `updated_by_user_id` INT(11) NULL DEFAULT NULL,
  `created_at` DATETIME(6) NOT NULL,
  `updated_at` DATETIME(6) NOT NULL,
  `deleted_at` DATETIME(6) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_drp_message` (`message_id`),
  KEY `idx_drp_guild` (`community_id`, `guild_id`, `deleted_at`, `id`),
  KEY `idx_drp_sync` (`guild_id`, `applied_revision`, `desired_revision`),
  KEY `fk_drp_created_by` (`created_by_user_id`),
  KEY `fk_drp_updated_by` (`updated_by_user_id`),
  CONSTRAINT `fk_drp_guild` FOREIGN KEY (`community_id`, `guild_id`) REFERENCES `community_discord` (`community_id`, `guild_id`),
  CONSTRAINT `fk_drp_created_by` FOREIGN KEY (`created_by_user_id`) REFERENCES `users` (`id`),
  CONSTRAINT `fk_drp_updated_by` FOREIGN KEY (`updated_by_user_id`) REFERENCES `users` (`id`),
  CONSTRAINT `ck_drp_style` CHECK (`style` IN ('BUTTONS', 'SELECT')),
  CONSTRAINT `ck_drp_max_choices` CHECK (`max_choices` IS NULL OR `max_choices` BETWEEN 1 AND 25),
  CONSTRAINT `ck_drp_level` CHECK (`required_min_level` IS NULL OR `required_min_level` BETWEEN 1 AND 1000),
  CONSTRAINT `ck_drp_required_role` CHECK (
    (`required_role_id` IS NULL AND `required_role_name` IS NULL)
    OR (`required_role_id` IS NOT NULL AND `required_role_id` > 0)),
  CONSTRAINT `ck_drp_ids` CHECK (`guild_id` > 0 AND `channel_id` > 0 AND (`message_id` IS NULL OR `message_id` > 0)),
  CONSTRAINT `ck_drp_revisions` CHECK (`desired_revision` >= 1 AND `applied_revision` >= 0
    AND `applied_revision` <= `desired_revision`),
  CONSTRAINT `ck_drp_title` CHECK (CHAR_LENGTH(TRIM(`title`)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- One option per role in a panel, in display order (Discord allows 25 buttons
-- or 25 select options per message).
CREATE TABLE `discord_role_panel_options` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `panel_id` BIGINT(20) NOT NULL,
  `role_id` BIGINT(20) NOT NULL,
  `label` VARCHAR(80) NOT NULL,
  `description` VARCHAR(100) NULL DEFAULT NULL,
  `emoji` VARCHAR(64) NULL DEFAULT NULL,
  `position` SMALLINT(6) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_drpo_role` (`panel_id`, `role_id`),
  UNIQUE KEY `uq_drpo_position` (`panel_id`, `position`),
  CONSTRAINT `fk_drpo_panel` FOREIGN KEY (`panel_id`) REFERENCES `discord_role_panels` (`id`) ON DELETE CASCADE,
  CONSTRAINT `ck_drpo_role` CHECK (`role_id` > 0),
  CONSTRAINT `ck_drpo_position` CHECK (`position` BETWEEN 0 AND 24),
  CONSTRAINT `ck_drpo_label` CHECK (CHAR_LENGTH(TRIM(`label`)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
