-- Expand only: three new tables, no DML and no change to existing objects.
-- Raffles (sorteios) of a Discord guild. BraFurries-API creates, draws, cancels
-- and redraws; Coddy publishes the message and records entries, charging coins
-- in the same transaction. All DATETIME values are UTC.

-- 1) The raffle. The row is the lock every entry, draw and cancellation takes
--    first (SELECT ... FOR UPDATE), so nobody enters a closed raffle.
CREATE TABLE `guild_raffles` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `guild_id` BIGINT(20) NOT NULL,
  `channel_id` BIGINT(20) NOT NULL,
  `channel_name` VARCHAR(100) NOT NULL,
  `message_id` BIGINT(20) NULL,
  `title` VARCHAR(100) NOT NULL,
  `description` VARCHAR(1500) NULL,
  `prize` VARCHAR(200) NOT NULL,
  `prize_coins` INT(11) NOT NULL DEFAULT 0 COMMENT 'Coins for each winner',
  `prize_role_id` BIGINT(20) NULL,
  `prize_role_name` VARCHAR(100) NULL,
  `prize_role_seconds` INT(11) NULL,
  `winner_count` TINYINT(3) UNSIGNED NOT NULL,
  `entry_price` INT(11) NOT NULL DEFAULT 0,
  `required_role_id` BIGINT(20) NULL,
  `required_role_name` VARCHAR(100) NULL,
  `min_level` INT(11) NULL,
  `min_member_days` INT(11) NULL,
  `ends_at` DATETIME(6) NOT NULL,
  `status` VARCHAR(12) NOT NULL DEFAULT 'PUBLISHING',
  `announcement` VARCHAR(12) NOT NULL DEFAULT 'NONE',
  `last_error_code` VARCHAR(64) NULL,
  `created_by_user_id` INT(11) NULL,
  `created_at` DATETIME(6) NOT NULL,
  `updated_at` DATETIME(6) NOT NULL,
  `finished_at` DATETIME(6) NULL,
  PRIMARY KEY (`id`),
  KEY `idx_gr_due` (`status`, `ends_at`, `id`),
  KEY `idx_gr_announcement` (`announcement`, `updated_at`),
  KEY `idx_gr_guild` (`guild_id`, `id`),
  CONSTRAINT `fk_gr_guild` FOREIGN KEY (`guild_id`)
    REFERENCES `community_discord` (`guild_id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_gr_creator` FOREIGN KEY (`created_by_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_gr_status` CHECK (`status` IN ('PUBLISHING', 'OPEN', 'DRAWN', 'CANCELLED')),
  CONSTRAINT `ck_gr_open` CHECK (`status` NOT IN ('OPEN', 'DRAWN') OR `message_id` IS NOT NULL),
  CONSTRAINT `ck_gr_announcement` CHECK (`announcement` IN ('NONE', 'PENDING', 'SENDING', 'SENT', 'UNCONFIRMED', 'FAILED')),
  CONSTRAINT `ck_gr_winners` CHECK (`winner_count` BETWEEN 1 AND 20),
  CONSTRAINT `ck_gr_amounts` CHECK (`entry_price` >= 0 AND `prize_coins` >= 0),
  CONSTRAINT `ck_gr_requirements` CHECK (
    (`min_level` IS NULL OR `min_level` > 0) AND (`min_member_days` IS NULL OR `min_member_days` > 0)
  ),
  CONSTRAINT `ck_gr_prize_role` CHECK (
    (`prize_role_id` IS NULL AND `prize_role_seconds` IS NULL)
    OR (`prize_role_id` > 0 AND `prize_role_seconds` > 0)
  )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 2) One entry per person. paid_amount is what a cancellation gives back;
--    leaving an open raffle deletes the row and returns it.
CREATE TABLE `guild_raffle_entries` (
  `raffle_id` BIGINT(20) NOT NULL,
  `user_id` INT(11) NOT NULL,
  `discord_user_id` BIGINT(20) NOT NULL,
  `paid_amount` INT(11) NOT NULL DEFAULT 0,
  `created_at` DATETIME(6) NOT NULL,
  PRIMARY KEY (`raffle_id`, `user_id`),
  UNIQUE KEY `uq_gre_discord_user` (`raffle_id`, `discord_user_id`),
  KEY `idx_gre_user` (`user_id`),
  CONSTRAINT `fk_gre_raffle` FOREIGN KEY (`raffle_id`)
    REFERENCES `guild_raffles` (`id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_gre_user` FOREIGN KEY (`user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `ck_gre_paid` CHECK (`paid_amount` >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 3) Everyone ever drawn. A replaced winner stays recorded with who asked and
--    why, and uq_grw_person keeps them from being drawn again.
CREATE TABLE `guild_raffle_winners` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `raffle_id` BIGINT(20) NOT NULL,
  `user_id` INT(11) NOT NULL,
  `discord_user_id` BIGINT(20) NOT NULL,
  `status` VARCHAR(12) NOT NULL DEFAULT 'ACTIVE',
  `coins_awarded` INT(11) NOT NULL DEFAULT 0,
  `role_grant_id` INT(11) NULL COMMENT 'user_temp_roles.id; no FK because finished grants are pruned',
  `role_grant_extended` TINYINT(1) NOT NULL DEFAULT 0,
  `replaced_by_user_id` INT(11) NULL COMMENT 'Staff member who asked for the redraw',
  `replace_reason` VARCHAR(200) NULL,
  `replaced_at` DATETIME(6) NULL,
  `created_at` DATETIME(6) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_grw_person` (`raffle_id`, `user_id`),
  CONSTRAINT `fk_grw_entry` FOREIGN KEY (`raffle_id`, `user_id`)
    REFERENCES `guild_raffle_entries` (`raffle_id`, `user_id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_grw_replacer` FOREIGN KEY (`replaced_by_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_grw_status` CHECK (`status` IN ('ACTIVE', 'REPLACED')),
  CONSTRAINT `ck_grw_replaced` CHECK (`status` = 'ACTIVE' OR (`replaced_at` IS NOT NULL AND `replace_reason` IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
