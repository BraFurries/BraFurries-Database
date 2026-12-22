-- Expand only. Economy managed from the Coddy site (coddy.brafurries.com.br and
-- the BraFurries dashboard). Legacy rows and Coddy behaviour stay valid:
--   * every new column is nullable or has a default equal to today's behaviour;
--   * no DML, no backfill; legacy store items keep service_type NULL and their
--     code-registered service handlers.

-- Guild economy settings. economy_enabled=1 keeps every existing guild as it is.
-- message_cooldown_seconds: minimum interval between rewarded messages of the
-- same member (NULL = Coddy default). message_points / daily_max_points already
-- exist and become "coins per message" / "daily message cap".
ALTER TABLE config_economy
  ADD COLUMN economy_enabled TINYINT(1) NOT NULL DEFAULT 1,
  ADD COLUMN message_cooldown_seconds INT(11) NULL;

-- Store items. `active`=0 pauses sales; `archived_at` removes the item from the
-- store while inventory rows (FK) and history remain. A TEMPORARY_ROLE service
-- grants `service_role_id` in `service_guild_id` for `duration` seconds when the
-- buyer uses it (applied through the existing user_temp_roles reconciler).
-- The guild is validated against community_discord by the API and Coddy; no FK
-- so that unlinking a guild is never blocked by a store item.
ALTER TABLE community_store
  ADD COLUMN item_description VARCHAR(200) NULL,
  ADD COLUMN active TINYINT(1) NOT NULL DEFAULT 1,
  ADD COLUMN archived_at DATETIME(6) NULL,
  ADD COLUMN service_type VARCHAR(24) NULL,
  ADD COLUMN service_guild_id BIGINT(20) NULL,
  ADD COLUMN service_role_id BIGINT(20) NULL,
  ADD COLUMN created_at DATETIME(6) NULL,
  ADD COLUMN updated_at DATETIME(6) NULL,
  ADD KEY idx_cs_community_listing (community_id, archived_at, active, id),
  ADD CONSTRAINT ck_cs_service_type CHECK (service_type IS NULL OR service_type = 'TEMPORARY_ROLE'),
  ADD CONSTRAINT ck_cs_service_shape CHECK (
    service_type IS NULL OR (
      is_service = b'1'
      AND service_guild_id IS NOT NULL AND service_guild_id > 0
      AND service_role_id IS NOT NULL AND service_role_id > 0
      AND duration IS NOT NULL AND duration > 0
    )
  ),
  ADD CONSTRAINT ck_cs_active CHECK (active IN (0, 1));

-- Daily counters for coins earned by chatting, per guild and Discord account.
-- reward_date is the America/Sao_Paulo calendar day computed by Coddy. Keyed
-- by the Discord snowflake (no platform-user FK, unaffected by account merges).
-- Disposable after a few days; Coddy prunes old rows.
CREATE TABLE economy_message_reward_days (
  guild_id BIGINT(20) NOT NULL,
  discord_user_id BIGINT(20) NOT NULL,
  reward_date DATE NOT NULL,
  points_earned INT(11) NOT NULL DEFAULT 0,
  messages_rewarded INT(11) NOT NULL DEFAULT 0,
  last_reward_at DATETIME(6) NOT NULL,
  PRIMARY KEY (guild_id, discord_user_id, reward_date),
  KEY idx_emrd_reward_date (reward_date),
  CONSTRAINT fk_emrd_guild FOREIGN KEY (guild_id)
    REFERENCES community_discord (guild_id) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT ck_emrd_counts CHECK (points_earned >= 0 AND messages_rewarded >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
