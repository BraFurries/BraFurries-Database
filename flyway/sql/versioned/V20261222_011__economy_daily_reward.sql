-- Economy: daily reward with streak (/eco diario), BraFurries-Discord#16.
-- Expand only, OFF by default (daily_reward_coins = 0), no backfill.
-- API owns the settings (site, Economia); Coddy grants the reward.
ALTER TABLE config_economy
  ADD COLUMN daily_reward_coins INT(11) NOT NULL DEFAULT 0,
  ADD COLUMN daily_streak_bonus INT(11) NOT NULL DEFAULT 0,
  ADD COLUMN daily_streak_max_days INT(11) NOT NULL DEFAULT 7,
  ADD CONSTRAINT ck_ce_daily_reward_coins CHECK (daily_reward_coins BETWEEN 0 AND 1000000),
  ADD CONSTRAINT ck_ce_daily_streak_bonus CHECK (daily_streak_bonus BETWEEN 0 AND 100000),
  ADD CONSTRAINT ck_ce_daily_streak_max_days CHECK (daily_streak_max_days BETWEEN 1 AND 365);

-- Last claim and current streak per guild and Discord account. The row is locked
-- on claim, so double clicks or two Coddy replicas never pay twice the same day.
-- claim_date is the America/Sao_Paulo calendar day computed by Coddy. Keyed by
-- the Discord snowflake, like economy_message_reward_days.
CREATE TABLE economy_daily_claims (
  guild_id BIGINT(20) NOT NULL,
  discord_user_id BIGINT(20) NOT NULL,
  last_claim_date DATE NOT NULL,
  streak_days INT(11) NOT NULL,
  best_streak_days INT(11) NOT NULL,
  total_claims INT(11) NOT NULL,
  last_reward INT(11) NOT NULL,
  updated_at DATETIME(6) NOT NULL,
  PRIMARY KEY (guild_id, discord_user_id),
  CONSTRAINT fk_edc_guild FOREIGN KEY (guild_id)
    REFERENCES community_discord (guild_id) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT ck_edc_counts CHECK (
    streak_days >= 1 AND best_streak_days >= streak_days AND total_claims >= 1 AND last_reward >= 0
  )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
