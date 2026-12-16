-- Additive final-decision designations per versioned stage. No backfill.
-- API owns authorization; an empty set keeps the current manager-only behaviour.
CREATE TABLE `recruitment_stage_deciders` (
  `id` BIGINT(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `community_id` INT(11) NOT NULL,
  `process_version_id` BIGINT(20) UNSIGNED NOT NULL,
  `stage_id` BIGINT(20) UNSIGNED NOT NULL,
  `user_id` INT(11) NULL,
  `role_id` INT(11) NULL,
  `created_by_user_id` INT(11) NOT NULL,
  `created_at` DATETIME(6) NOT NULL DEFAULT (UTC_TIMESTAMP(6)),
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_rsd_user` (`community_id`, `stage_id`, `user_id`),
  UNIQUE KEY `uq_rsd_role` (`community_id`, `stage_id`, `role_id`),
  KEY `idx_rsd_version` (`community_id`, `process_version_id`, `stage_id`),
  CONSTRAINT `fk_rsd_stage` FOREIGN KEY (`community_id`, `process_version_id`, `stage_id`)
    REFERENCES `recruitment_stages` (`community_id`, `process_version_id`, `id`)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `fk_rsd_user` FOREIGN KEY (`community_id`, `user_id`)
    REFERENCES `user_community_status` (`community_id`, `user_id`)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `fk_rsd_role` FOREIGN KEY (`community_id`, `role_id`)
    REFERENCES `community_team_roles` (`community_id`, `id`)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `fk_rsd_creator` FOREIGN KEY (`created_by_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `ck_rsd_target` CHECK (
    (`user_id` IS NOT NULL AND `role_id` IS NULL) OR
    (`user_id` IS NULL AND `role_id` IS NOT NULL)
  )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
