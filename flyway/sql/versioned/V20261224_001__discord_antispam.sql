-- Anti-spam: per-guild settings, exemptions and incidents. Expand only: three new empty
-- tables, nothing existing changes.
--
-- Control plane: the API writes settings and exemptions (no row = module off).
-- Runtime: Coddy reads them (short cache), detects spam in memory without storing
-- message content, deletes the messages, applies a Discord timeout and records an incident.
-- Incidents feed escalation (repeat offenders get longer timeouts) and the site's
-- "recent incidents" list; Coddy prunes them after 30 days.
-- Times are UTC, written explicitly by the writers.

CREATE TABLE `discord_antispam_settings` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `community_id` INT(11) NOT NULL,
  `guild_id` BIGINT(20) NOT NULL,
  `enabled` TINYINT(1) NOT NULL DEFAULT 0,
  `flood_enabled` TINYINT(1) NOT NULL DEFAULT 1,
  `flood_messages` SMALLINT(6) NOT NULL DEFAULT 6,
  `flood_seconds` SMALLINT(6) NOT NULL DEFAULT 5,
  `repeat_enabled` TINYINT(1) NOT NULL DEFAULT 1,
  `repeat_messages` SMALLINT(6) NOT NULL DEFAULT 3,
  `repeat_seconds` SMALLINT(6) NOT NULL DEFAULT 60,
  `mentions_enabled` TINYINT(1) NOT NULL DEFAULT 1,
  `mentions_max` SMALLINT(6) NOT NULL DEFAULT 6,
  `invites_enabled` TINYINT(1) NOT NULL DEFAULT 0,
  `timeout_minutes` INT(11) NOT NULL DEFAULT 10,
  `escalate` TINYINT(1) NOT NULL DEFAULT 1,
  `updated_by_user_id` INT(11) NULL DEFAULT NULL,
  `created_at` DATETIME(6) NOT NULL,
  `updated_at` DATETIME(6) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_das_guild` (`guild_id`),
  KEY `fk_das_community_guild` (`community_id`, `guild_id`),
  KEY `fk_das_updated_by` (`updated_by_user_id`),
  CONSTRAINT `fk_das_guild` FOREIGN KEY (`community_id`, `guild_id`) REFERENCES `community_discord` (`community_id`, `guild_id`),
  CONSTRAINT `fk_das_updated_by` FOREIGN KEY (`updated_by_user_id`) REFERENCES `users` (`id`),
  CONSTRAINT `ck_das_flags` CHECK (`enabled` IN (0, 1) AND `flood_enabled` IN (0, 1) AND `repeat_enabled` IN (0, 1)
    AND `mentions_enabled` IN (0, 1) AND `invites_enabled` IN (0, 1) AND `escalate` IN (0, 1)),
  CONSTRAINT `ck_das_flood` CHECK (`flood_messages` BETWEEN 3 AND 30 AND `flood_seconds` BETWEEN 2 AND 60),
  CONSTRAINT `ck_das_repeat` CHECK (`repeat_messages` BETWEEN 2 AND 10 AND `repeat_seconds` BETWEEN 5 AND 600),
  CONSTRAINT `ck_das_mentions` CHECK (`mentions_max` BETWEEN 3 AND 50),
  -- Discord timeouts last at most 28 days.
  CONSTRAINT `ck_das_timeout` CHECK (`timeout_minutes` BETWEEN 1 AND 40320),
  CONSTRAINT `ck_das_guild` CHECK (`guild_id` > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- What the module ignores: members with a role, messages in a channel (threads follow
-- their parent), and invites to the servers behind the listed invite codes.
CREATE TABLE `discord_antispam_exemptions` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `settings_id` BIGINT(20) NOT NULL,
  `kind` VARCHAR(8) NOT NULL,
  `value` VARCHAR(40) COLLATE utf8mb4_bin NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_dae_value` (`settings_id`, `kind`, `value`),
  CONSTRAINT `fk_dae_settings` FOREIGN KEY (`settings_id`) REFERENCES `discord_antispam_settings` (`id`) ON DELETE CASCADE,
  CONSTRAINT `ck_dae_kind` CHECK (`kind` IN ('ROLE', 'CHANNEL', 'INVITE')),
  CONSTRAINT `ck_dae_value` CHECK (
    (`kind` IN ('ROLE', 'CHANNEL') AND `value` REGEXP '^[1-9][0-9]{15,19}$')
    OR (`kind` = 'INVITE' AND `value` REGEXP '^[A-Za-z0-9-]{2,32}$'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- One row per action taken. No message content is stored.
CREATE TABLE `discord_antispam_incidents` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `guild_id` BIGINT(20) NOT NULL,
  `user_id` BIGINT(20) NOT NULL,
  `user_name` VARCHAR(100) NULL DEFAULT NULL,
  `kind` VARCHAR(8) NOT NULL,
  `channel_id` BIGINT(20) NOT NULL,
  `deleted_count` SMALLINT(6) NOT NULL DEFAULT 0,
  `timeout_minutes` INT(11) NULL DEFAULT NULL,
  `action_error` VARCHAR(255) NULL DEFAULT NULL,
  `created_at` DATETIME(6) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_dai_user` (`guild_id`, `user_id`, `created_at`),
  KEY `idx_dai_recent` (`guild_id`, `created_at`),
  KEY `idx_dai_created` (`created_at`),
  CONSTRAINT `ck_dai_kind` CHECK (`kind` IN ('FLOOD', 'REPEAT', 'MENTIONS', 'INVITE')),
  CONSTRAINT `ck_dai_ids` CHECK (`guild_id` > 0 AND `user_id` > 0 AND `channel_id` > 0),
  CONSTRAINT `ck_dai_counts` CHECK (`deleted_count` >= 0
    AND (`timeout_minutes` IS NULL OR `timeout_minutes` BETWEEN 1 AND 40320))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
