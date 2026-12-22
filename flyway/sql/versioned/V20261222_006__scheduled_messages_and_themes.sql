-- Expand only: four new tables, no DML and no change to existing objects.
-- BraFurries-API owns every row and the clock; Coddy only executes the Discord
-- effects the API requests. All DATETIME values are UTC. The guild is the tenant
-- key (community_discord.guild_id is unique per Community).

-- 1) Reusable messages shared by the people who manage the guild.
CREATE TABLE `guild_message_templates` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `guild_id` BIGINT(20) NOT NULL,
  `name` VARCHAR(80) NOT NULL,
  `message_json` LONGTEXT NOT NULL,
  `updated_by_user_id` INT(11) NULL,
  `created_at` DATETIME(6) NOT NULL,
  `updated_at` DATETIME(6) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_gmt_guild_name` (`guild_id`, `name`),
  CONSTRAINT `fk_gmt_guild` FOREIGN KEY (`guild_id`)
    REFERENCES `community_discord` (`guild_id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_gmt_updated_by` FOREIGN KEY (`updated_by_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_gmt_message_json` CHECK (JSON_VALID(`message_json`))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 2) Scheduled messages. `owner_user_id` is the person whose live Discord
--    permissions authorize each send. `next_run_at` is claimed (moved forward)
--    in the same transaction that inserts the delivery, before Discord is called.
CREATE TABLE `guild_message_schedules` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `guild_id` BIGINT(20) NOT NULL,
  `name` VARCHAR(80) NOT NULL,
  `webhook_id` BIGINT(20) NOT NULL,
  `channel_name` VARCHAR(100) NOT NULL,
  `message_json` LONGTEXT NOT NULL,
  `recurrence` VARCHAR(8) NOT NULL,
  `time_zone` VARCHAR(64) NOT NULL,
  `local_date` DATE NULL,
  `local_time` TIME NOT NULL,
  `weekdays` TINYINT(3) UNSIGNED NULL COMMENT 'Bit mask: 1=Monday ... 64=Sunday',
  `day_of_month` TINYINT(3) UNSIGNED NULL,
  `status` VARCHAR(12) NOT NULL DEFAULT 'ACTIVE',
  `next_run_at` DATETIME(6) NULL,
  `last_error_code` VARCHAR(64) NULL,
  `owner_user_id` INT(11) NULL,
  `version` BIGINT(20) UNSIGNED NOT NULL DEFAULT 0,
  `created_at` DATETIME(6) NOT NULL,
  `updated_at` DATETIME(6) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_gms_due` (`status`, `next_run_at`, `id`),
  KEY `idx_gms_guild` (`guild_id`, `status`, `next_run_at`),
  CONSTRAINT `fk_gms_guild` FOREIGN KEY (`guild_id`)
    REFERENCES `community_discord` (`guild_id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_gms_owner` FOREIGN KEY (`owner_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_gms_message_json` CHECK (JSON_VALID(`message_json`)),
  CONSTRAINT `ck_gms_status` CHECK (`status` IN ('ACTIVE', 'PAUSED', 'COMPLETED')),
  CONSTRAINT `ck_gms_next_run` CHECK (`status` <> 'ACTIVE' OR `next_run_at` IS NOT NULL),
  CONSTRAINT `ck_gms_recurrence` CHECK (
    (`recurrence` = 'ONCE' AND `local_date` IS NOT NULL AND `weekdays` IS NULL AND `day_of_month` IS NULL)
    OR (`recurrence` = 'DAILY' AND `local_date` IS NULL AND `weekdays` IS NULL AND `day_of_month` IS NULL)
    OR (`recurrence` = 'WEEKLY' AND `local_date` IS NULL AND `weekdays` BETWEEN 1 AND 127 AND `day_of_month` IS NULL)
    OR (`recurrence` = 'MONTHLY' AND `local_date` IS NULL AND `weekdays` IS NULL AND `day_of_month` BETWEEN 1 AND 31)
  )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 3) One row per attempted send (manual or scheduled), without the message text.
--    uq_gmd_occurrence makes a second send of the same occurrence impossible;
--    SENDING left behind by a crash becomes UNCONFIRMED and is never replayed.
CREATE TABLE `guild_message_deliveries` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `guild_id` BIGINT(20) NOT NULL,
  `schedule_id` BIGINT(20) NULL,
  `scheduled_for` DATETIME(6) NULL,
  `label` VARCHAR(80) NULL,
  `webhook_id` BIGINT(20) NOT NULL,
  `channel_id` BIGINT(20) NULL,
  `discord_message_id` BIGINT(20) NULL,
  `actor_user_id` INT(11) NULL,
  `status` VARCHAR(12) NOT NULL,
  `error_code` VARCHAR(64) NULL,
  `created_at` DATETIME(6) NOT NULL,
  `finished_at` DATETIME(6) NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_gmd_occurrence` (`schedule_id`, `scheduled_for`),
  KEY `idx_gmd_guild` (`guild_id`, `id`),
  KEY `idx_gmd_stale` (`status`, `created_at`),
  CONSTRAINT `fk_gmd_guild` FOREIGN KEY (`guild_id`)
    REFERENCES `community_discord` (`guild_id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_gmd_schedule` FOREIGN KEY (`schedule_id`)
    REFERENCES `guild_message_schedules` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `fk_gmd_actor` FOREIGN KEY (`actor_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_gmd_status` CHECK (`status` IN ('SENDING', 'SENT', 'REJECTED', 'UNCONFIRMED', 'MISSED')),
  CONSTRAINT `ck_gmd_sent` CHECK (`status` <> 'SENT' OR (`channel_id` IS NOT NULL AND `discord_message_id` IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 4) Scheduled theme application and/or return to the previous look. Effects run
--    through the existing discord_theme_operations, whose unique operation_key
--    ("schedule-<id>-apply|restore-<owner>") prevents a repeated operation.
--    application_id is set once the theme is applied (or already was).
CREATE TABLE `discord_theme_schedules` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `guild_id` BIGINT(20) NOT NULL,
  `theme_id` BIGINT(20) NOT NULL,
  `apply_at` DATETIME(6) NULL,
  `restore_at` DATETIME(6) NULL,
  `application_id` BIGINT(20) NULL,
  `status` VARCHAR(12) NOT NULL,
  `last_error_code` VARCHAR(64) NULL,
  `owner_user_id` INT(11) NULL,
  `created_at` DATETIME(6) NOT NULL,
  `updated_at` DATETIME(6) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_dts_open` (`status`, `id`),
  KEY `idx_dts_guild` (`guild_id`, `status`, `id`),
  KEY `idx_dts_theme` (`guild_id`, `theme_id`),
  KEY `idx_dts_application` (`guild_id`, `application_id`),
  CONSTRAINT `fk_dts_theme` FOREIGN KEY (`guild_id`, `theme_id`)
    REFERENCES `discord_themes` (`guild_id`, `id`) ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `fk_dts_application` FOREIGN KEY (`guild_id`, `application_id`)
    REFERENCES `discord_theme_applications` (`guild_id`, `id`) ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `fk_dts_owner` FOREIGN KEY (`owner_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_dts_status` CHECK (`status` IN ('SCHEDULED', 'APPLIED', 'PAUSED', 'COMPLETED', 'FAILED', 'CANCELLED')),
  CONSTRAINT `ck_dts_window` CHECK (
    (`apply_at` IS NOT NULL AND (`restore_at` IS NULL OR `restore_at` > `apply_at`))
    OR (`apply_at` IS NULL AND `restore_at` IS NOT NULL AND `application_id` IS NOT NULL)
  ),
  CONSTRAINT `ck_dts_applied` CHECK (`status` NOT IN ('APPLIED', 'COMPLETED') OR `application_id` IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
