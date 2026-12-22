-- Expand only: three new tables, no DML and no change to existing objects.
-- Configurable Discord forms of a guild. BraFurries-API manages forms and
-- decides responses; Coddy publishes the message, shows the questions and
-- records responses. The Portaria engine (form_flows, form_questions,
-- form_submissions, form_decisions, form_published_messages) is untouched.
-- All DATETIME values are UTC.

-- 1) The form. The row is the lock every submission takes first
--    (SELECT ... FOR UPDATE), so limits and closing hold under concurrency.
CREATE TABLE `guild_forms` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `guild_id` BIGINT(20) NOT NULL,
  `title` VARCHAR(45) NOT NULL COMMENT 'Discord limit for a modal title',
  `description` VARCHAR(1500) NULL,
  `button_label` VARCHAR(80) NOT NULL,
  `channel_id` BIGINT(20) NOT NULL,
  `channel_name` VARCHAR(100) NOT NULL,
  `message_id` BIGINT(20) NULL,
  `responses_channel_id` BIGINT(20) NULL COMMENT 'NULL keeps responses only on the site',
  `responses_channel_name` VARCHAR(100) NULL,
  `review` TINYINT(1) NOT NULL DEFAULT 0 COMMENT '1 when responses are approved or rejected',
  `notify_decision` TINYINT(1) NOT NULL DEFAULT 0,
  `approved_role_id` BIGINT(20) NULL,
  `approved_role_name` VARCHAR(100) NULL,
  `required_role_id` BIGINT(20) NULL,
  `required_role_name` VARCHAR(100) NULL,
  `submit_limit` VARCHAR(12) NOT NULL DEFAULT 'NONE',
  `cooldown_hours` INT(11) NULL,
  `closes_at` DATETIME(6) NULL,
  `status` VARCHAR(12) NOT NULL DEFAULT 'DRAFT',
  `last_error_code` VARCHAR(64) NULL,
  `created_by_user_id` INT(11) NULL,
  `updated_by_user_id` INT(11) NULL,
  `created_at` DATETIME(6) NOT NULL,
  `updated_at` DATETIME(6) NOT NULL,
  `archived_at` DATETIME(6) NULL COMMENT 'Deleted on the site; responses are kept',
  PRIMARY KEY (`id`),
  KEY `idx_gf_guild` (`guild_id`, `archived_at`, `id`),
  KEY `idx_gf_status` (`status`, `closes_at`, `id`),
  CONSTRAINT `fk_gf_guild` FOREIGN KEY (`guild_id`)
    REFERENCES `community_discord` (`guild_id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_gf_creator` FOREIGN KEY (`created_by_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `fk_gf_updater` FOREIGN KEY (`updated_by_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_gf_status` CHECK (`status` IN ('DRAFT', 'PUBLISHING', 'OPEN', 'CLOSED')),
  CONSTRAINT `ck_gf_open` CHECK (`status` <> 'OPEN' OR `message_id` IS NOT NULL),
  CONSTRAINT `ck_gf_flags` CHECK (`review` IN (0, 1) AND `notify_decision` IN (0, 1)),
  CONSTRAINT `ck_gf_review` CHECK (`review` = 1 OR (`approved_role_id` IS NULL AND `notify_decision` = 0)),
  CONSTRAINT `ck_gf_limit` CHECK (
    (`submit_limit` IN ('NONE', 'ONCE') AND `cooldown_hours` IS NULL)
    OR (`submit_limit` = 'COOLDOWN' AND `cooldown_hours` IS NOT NULL AND `cooldown_hours` > 0)
  )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 2) Questions, immutable once written. Editing them adds a version, so every
--    response is always read with the questions the person answered.
CREATE TABLE `guild_form_versions` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `form_id` BIGINT(20) NOT NULL,
  `number` INT(11) NOT NULL,
  `questions_json` LONGTEXT NOT NULL,
  `created_by_user_id` INT(11) NULL,
  `created_at` DATETIME(6) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_gfv_number` (`form_id`, `number`),
  UNIQUE KEY `uq_gfv_form` (`form_id`, `id`),
  CONSTRAINT `fk_gfv_form` FOREIGN KEY (`form_id`)
    REFERENCES `guild_forms` (`id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_gfv_creator` FOREIGN KEY (`created_by_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_gfv_number` CHECK (`number` > 0),
  CONSTRAINT `ck_gfv_questions` CHECK (JSON_VALID(`questions_json`))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 3) One response per Discord interaction. Role and notice are effects of a
--    decision, tracked apart: giving a role is safe to repeat, a DM is not.
CREATE TABLE `guild_form_responses` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `form_id` BIGINT(20) NOT NULL,
  `version_id` BIGINT(20) NOT NULL,
  `user_id` INT(11) NOT NULL,
  `discord_user_id` BIGINT(20) NOT NULL,
  `interaction_id` BIGINT(20) NOT NULL COMMENT 'Discord interaction snowflake; deduplicates submissions',
  `answers_json` LONGTEXT NOT NULL,
  `status` VARCHAR(12) NOT NULL,
  `posted_channel_id` BIGINT(20) NULL,
  `posted_message_id` BIGINT(20) NULL,
  `decided_by_user_id` INT(11) NULL,
  `decision_reason` VARCHAR(500) NULL,
  `decided_at` DATETIME(6) NULL,
  `role_status` VARCHAR(12) NOT NULL DEFAULT 'NONE',
  `notice_status` VARCHAR(12) NOT NULL DEFAULT 'NONE',
  `effect_error_code` VARCHAR(64) NULL,
  `created_at` DATETIME(6) NOT NULL,
  `updated_at` DATETIME(6) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_gfr_interaction` (`interaction_id`),
  KEY `idx_gfr_form` (`form_id`, `status`, `id`),
  KEY `idx_gfr_version` (`form_id`, `version_id`),
  KEY `idx_gfr_person` (`form_id`, `user_id`, `created_at`),
  KEY `idx_gfr_role` (`role_status`, `updated_at`),
  KEY `idx_gfr_notice` (`notice_status`, `updated_at`),
  CONSTRAINT `fk_gfr_version` FOREIGN KEY (`form_id`, `version_id`)
    REFERENCES `guild_form_versions` (`form_id`, `id`) ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT `fk_gfr_user` FOREIGN KEY (`user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `fk_gfr_decider` FOREIGN KEY (`decided_by_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT `ck_gfr_status` CHECK (`status` IN ('RECEIVED', 'PENDING', 'APPROVED', 'REJECTED')),
  CONSTRAINT `ck_gfr_decided` CHECK (`status` IN ('RECEIVED', 'PENDING') OR `decided_at` IS NOT NULL),
  CONSTRAINT `ck_gfr_answers` CHECK (JSON_VALID(`answers_json`)),
  CONSTRAINT `ck_gfr_role` CHECK (`role_status` IN ('NONE', 'PENDING', 'DONE', 'FAILED')),
  CONSTRAINT `ck_gfr_notice` CHECK (`notice_status` IN ('NONE', 'PENDING', 'SENDING', 'DONE', 'FAILED', 'UNCONFIRMED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
