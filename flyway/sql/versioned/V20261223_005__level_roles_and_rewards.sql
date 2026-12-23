-- Expand only, no DML. Discord roles that follow a member's level and prizes for
-- reaching levels, both per server like user_level. All DATETIME values are UTC.

-- Highest level whose rewards were already settled for this member.
--   NULL = never settled: Coddy takes the level the member had before the next
--   change as the starting point, so nobody is paid for levels already passed.
-- Written with current_level in the same statement; Coddy settles rows where
-- rewards_level < current_level, also after a restart. Older Coddy ignores it.
ALTER TABLE `user_level`
  ADD COLUMN `rewards_level` INT(11) NULL DEFAULT NULL AFTER `current_level`;

-- 1) A member has only the role of the highest level reached. The API writes;
--    Coddy swaps the roles. A role taken out of the list stays as retired until
--    Coddy removes it from everyone, then Coddy deletes the row.
CREATE TABLE `guild_level_roles` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `guild_id` BIGINT(20) NOT NULL,
  `role_id` BIGINT(20) NOT NULL,
  `role_name` VARCHAR(100) NOT NULL,
  `min_level` INT(11) NOT NULL,
  `retired_at` DATETIME(6) NULL,
  `created_at` DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  `active_min_level` INT(11) GENERATED ALWAYS AS (CASE WHEN `retired_at` IS NULL THEN `min_level` ELSE NULL END) STORED,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_glr_guild_role` (`guild_id`, `role_id`),
  UNIQUE KEY `uq_glr_guild_level` (`guild_id`, `active_min_level`),
  CONSTRAINT `fk_glr_guild` FOREIGN KEY (`guild_id`) REFERENCES `community_discord` (`guild_id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `ck_glr_level` CHECK (`min_level` BETWEEN 1 AND 1000),
  CONSTRAINT `ck_glr_role` CHECK (`role_id` > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 2) Prizes for one level (LEVEL) or for every multiple of it (EVERY). One row may
--    combine coins, a temporary role and a store item. Rewards are archived, not
--    edited, so grants always tell what was promised.
--    store_item_id has no FK: a removed item only skips that prize.
CREATE TABLE `guild_level_rewards` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `guild_id` BIGINT(20) NOT NULL,
  `trigger_type` VARCHAR(8) NOT NULL,
  `level_value` INT(11) NOT NULL,
  `coins` INT(11) NOT NULL DEFAULT 0,
  `role_id` BIGINT(20) NULL,
  `role_name` VARCHAR(100) NULL,
  `role_seconds` INT(11) NULL,
  `store_item_id` INT(11) NULL,
  `item_name` VARCHAR(100) NULL,
  `created_by_user_id` INT(11) NULL,
  `created_at` DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  `archived_at` DATETIME(6) NULL,
  PRIMARY KEY (`id`),
  KEY `idx_glrw_guild` (`guild_id`, `archived_at`, `level_value`, `id`),
  KEY `fk_glrw_author` (`created_by_user_id`),
  CONSTRAINT `fk_glrw_guild` FOREIGN KEY (`guild_id`) REFERENCES `community_discord` (`guild_id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_glrw_author` FOREIGN KEY (`created_by_user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL,
  CONSTRAINT `ck_glrw_trigger` CHECK (`trigger_type` IN ('LEVEL', 'EVERY')),
  CONSTRAINT `ck_glrw_level` CHECK (`level_value` BETWEEN 1 AND 1000),
  CONSTRAINT `ck_glrw_coins` CHECK (`coins` BETWEEN 0 AND 1000000),
  CONSTRAINT `ck_glrw_role` CHECK (
    (`role_id` IS NULL AND `role_seconds` IS NULL)
    OR (`role_id` IS NOT NULL AND `role_id` > 0 AND `role_seconds` IS NOT NULL AND `role_seconds` BETWEEN 3600 AND 31536000)
  ),
  CONSTRAINT `ck_glrw_prize` CHECK (`coins` > 0 OR `role_id` IS NOT NULL OR `store_item_id` IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 3) What each member received. The unique key makes a level pay once, even if
--    XP goes down and up again. Keyed by the Discord snowflake (no platform-user
--    FK, unaffected by account merges).
CREATE TABLE `guild_level_reward_grants` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `reward_id` BIGINT(20) NOT NULL,
  `discord_user_id` BIGINT(20) NOT NULL,
  `level` INT(11) NOT NULL,
  `coins` INT(11) NOT NULL DEFAULT 0,
  `role_id` BIGINT(20) NULL,
  `store_item_id` INT(11) NULL,
  `granted_at` DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_glrg_once` (`reward_id`, `discord_user_id`, `level`),
  CONSTRAINT `fk_glrg_reward` FOREIGN KEY (`reward_id`) REFERENCES `guild_level_rewards` (`id`) ON DELETE CASCADE,
  CONSTRAINT `ck_glrg_values` CHECK (`discord_user_id` > 0 AND `level` > 0 AND `coins` >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
