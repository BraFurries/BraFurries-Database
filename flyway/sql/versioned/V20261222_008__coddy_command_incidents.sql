-- Expand only. Durable history of Coddy command failures so staff can find who
-- was affected, mark the fix and (on explicit request) tell each person.
-- BraFurries-API#126 V1/V2. No DML, no backfill.
--
-- Written by Coddy (one row per failed invocation, idempotent on
-- invocation_kind + invocation_id); read and resolved by the API per
-- Community. Never stores command arguments, tokens or raw tracebacks: only
-- the exception class, a fingerprint for grouping and a short summary with
-- long numbers and e-mail addresses masked.
-- guild_id/channel_id/discord_user_id are Discord snowflakes (no FK: the guild
-- may not be linked to a Community and DMs have no guild). community_id is
-- resolved from community_discord at write time; NULL means "no tenant".
-- Times are UTC. Retention (default 90 days) is applied by Coddy.
CREATE TABLE coddy_command_incidents (
  id BIGINT(20) NOT NULL AUTO_INCREMENT,
  invocation_kind VARCHAR(16) NOT NULL,
  invocation_id BIGINT(20) NOT NULL,
  community_id INT(11) NULL,
  guild_id BIGINT(20) NULL,
  channel_id BIGINT(20) NULL,
  discord_user_id BIGINT(20) NULL,
  command_name VARCHAR(100) NOT NULL,
  error_type VARCHAR(120) NOT NULL,
  error_fingerprint CHAR(40) NOT NULL,
  error_summary VARCHAR(300) NULL,
  occurred_at DATETIME(6) NOT NULL,
  status VARCHAR(16) NOT NULL DEFAULT 'OPEN',
  resolved_at DATETIME(6) NULL,
  resolved_by_user_id INT(11) NULL,
  resolution_note VARCHAR(500) NULL,
  notification_status VARCHAR(16) NOT NULL DEFAULT 'NOT_REQUESTED',
  notification_requested_at DATETIME(6) NULL,
  notification_requested_by_user_id INT(11) NULL,
  notification_message VARCHAR(1000) NULL,
  notification_attempts INT(11) NOT NULL DEFAULT 0,
  notified_at DATETIME(6) NULL,
  notification_error VARCHAR(64) NULL,
  version INT(11) NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uq_cci_invocation (invocation_kind, invocation_id),
  KEY idx_cci_community_status (community_id, status, occurred_at),
  KEY idx_cci_community_fingerprint (community_id, error_fingerprint, occurred_at),
  KEY idx_cci_notification (notification_status, notification_requested_at),
  KEY idx_cci_occurred (occurred_at),
  CONSTRAINT fk_cci_community FOREIGN KEY (community_id)
    REFERENCES communities (id) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT fk_cci_resolved_by FOREIGN KEY (resolved_by_user_id)
    REFERENCES users (id) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT fk_cci_notification_requested_by FOREIGN KEY (notification_requested_by_user_id)
    REFERENCES users (id) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT ck_cci_kind CHECK (invocation_kind IN ('SLASH', 'PREFIX', 'COMPONENT')),
  CONSTRAINT ck_cci_status CHECK (status IN ('OPEN', 'RESOLVED', 'IGNORED')),
  CONSTRAINT ck_cci_notification_status CHECK (
    notification_status IN ('NOT_REQUESTED', 'PENDING', 'SENDING', 'SENT', 'FAILED')
  ),
  CONSTRAINT ck_cci_ids CHECK (
    invocation_id > 0
    AND (guild_id IS NULL OR guild_id > 0)
    AND (channel_id IS NULL OR channel_id > 0)
    AND (discord_user_id IS NULL OR discord_user_id > 0)
  ),
  CONSTRAINT ck_cci_attempts CHECK (notification_attempts >= 0),
  CONSTRAINT ck_cci_resolved_shape CHECK (status = 'OPEN' OR resolved_at IS NOT NULL),
  CONSTRAINT ck_cci_notification_shape CHECK (
    notification_status = 'NOT_REQUESTED'
    OR (notification_requested_at IS NOT NULL AND notification_message IS NOT NULL)
  ),
  CONSTRAINT ck_cci_sent_shape CHECK (notification_status <> 'SENT' OR notified_at IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
