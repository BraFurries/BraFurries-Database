-- Expand only. Store items that are Discord roles.
--   * TEMPORARY_ROLE (exists since V20261222_005): now applied at purchase time
--     by Coddy instead of waiting in the inventory; no schema change needed.
--   * EQUIPPABLE_ROLE (new): bought once, kept forever, equipped or unequipped
--     by the member from Discord or the site. Not a service: is_service=0,
--     no duration and one per member.
-- No DML: existing rows already satisfy the new CHECK (service_type is NULL or
-- TEMPORARY_ROLE with the same shape as before).

ALTER TABLE `community_store`
  DROP CONSTRAINT `ck_cs_service_type`,
  DROP CONSTRAINT `ck_cs_service_shape`;

ALTER TABLE `community_store`
  ADD CONSTRAINT `ck_cs_service_type` CHECK (`service_type` IS NULL OR `service_type` IN ('TEMPORARY_ROLE', 'EQUIPPABLE_ROLE')),
  ADD CONSTRAINT `ck_cs_service_shape` CHECK (
    `service_type` IS NULL
    OR (`service_type` = 'TEMPORARY_ROLE'
        AND `is_service` = b'1'
        AND `service_guild_id` IS NOT NULL AND `service_guild_id` > 0
        AND `service_role_id` IS NOT NULL AND `service_role_id` > 0
        AND `duration` IS NOT NULL AND `duration` > 0)
    OR (`service_type` = 'EQUIPPABLE_ROLE'
        AND `is_service` = b'0'
        AND `allow_multiple` = b'0'
        AND `service_guild_id` IS NOT NULL AND `service_guild_id` > 0
        AND `service_role_id` IS NOT NULL AND `service_role_id` > 0
        AND `duration` IS NULL)
  );

-- One row per member and role in a guild: ownership plus the desired state.
-- The API (site) and Coddy (Discord) only change `equipped` and mark the row
-- PENDING; Coddy's reconciler applies it in Discord and marks APPLIED/FAILED.
-- role_added_by_bot=1 only when Coddy added the role, so unequipping never
-- removes a role the member already had for another reason.
-- discord_user_id is the buyer's account at purchase time (Coddy acts on it).
CREATE TABLE `economy_owned_roles` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `community_id` INT(11) NOT NULL,
  `guild_id` BIGINT(20) NOT NULL,
  `owner_user_id` INT(11) NOT NULL,
  `discord_user_id` BIGINT(20) NOT NULL,
  `role_id` BIGINT(20) NOT NULL,
  `store_item_id` INT(11) NULL,
  `equipped` TINYINT(1) NOT NULL DEFAULT 1,
  `sync_status` VARCHAR(12) NOT NULL DEFAULT 'PENDING',
  `role_added_by_bot` TINYINT(1) NOT NULL DEFAULT 0,
  `last_error_code` VARCHAR(64) NULL,
  `acquired_at` DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  `updated_at` DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  `applied_at` DATETIME(6) NULL,
  `version` BIGINT(20) UNSIGNED NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_eor_owner_role` (`community_id`, `guild_id`, `owner_user_id`, `role_id`),
  KEY `idx_eor_member` (`guild_id`, `discord_user_id`, `id`),
  KEY `idx_eor_reconcile` (`sync_status`, `updated_at`, `id`),
  KEY `fk_eor_owner` (`owner_user_id`),
  KEY `fk_eor_item` (`store_item_id`),
  CONSTRAINT `fk_eor_guild` FOREIGN KEY (`community_id`, `guild_id`) REFERENCES `community_discord` (`community_id`, `guild_id`),
  CONSTRAINT `fk_eor_owner` FOREIGN KEY (`owner_user_id`) REFERENCES `users` (`id`),
  CONSTRAINT `fk_eor_item` FOREIGN KEY (`store_item_id`) REFERENCES `community_store` (`id`) ON DELETE SET NULL,
  CONSTRAINT `ck_eor_equipped` CHECK (`equipped` IN (0, 1)),
  CONSTRAINT `ck_eor_added` CHECK (`role_added_by_bot` IN (0, 1)),
  CONSTRAINT `ck_eor_sync` CHECK (`sync_status` IN ('PENDING', 'PROCESSING', 'APPLIED', 'FAILED')),
  CONSTRAINT `ck_eor_ids` CHECK (`guild_id` > 0 AND `discord_user_id` > 0 AND `role_id` > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
