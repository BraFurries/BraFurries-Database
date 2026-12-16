-- Additive frozen electorate per application stage. No backfill or data mutation.
-- API owns the snapshot creation, completeness check and vote authorization.
CREATE TABLE `recruitment_vote_electorates` (
  `community_id` INT(11) NOT NULL,
  `application_id` BIGINT(20) UNSIGNED NOT NULL,
  `stage_id` BIGINT(20) UNSIGNED NOT NULL,
  `member_count` INT(10) UNSIGNED NOT NULL,
  `frozen_at` DATETIME(6) NOT NULL DEFAULT (UTC_TIMESTAMP(6)),
  PRIMARY KEY (`community_id`, `application_id`, `stage_id`),
  CONSTRAINT `fk_rve_instance` FOREIGN KEY (`community_id`, `application_id`, `stage_id`)
    REFERENCES `recruitment_application_stages` (`community_id`, `application_id`, `stage_id`)
    ON UPDATE RESTRICT ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `recruitment_vote_electorate_members` (
  `community_id` INT(11) NOT NULL,
  `application_id` BIGINT(20) UNSIGNED NOT NULL,
  `stage_id` BIGINT(20) UNSIGNED NOT NULL,
  `voter_user_id` INT(11) NOT NULL,
  PRIMARY KEY (`community_id`, `application_id`, `stage_id`, `voter_user_id`),
  KEY `idx_rvem_voter` (`community_id`, `voter_user_id`),
  CONSTRAINT `fk_rvem_electorate` FOREIGN KEY (`community_id`, `application_id`, `stage_id`)
    REFERENCES `recruitment_vote_electorates` (`community_id`, `application_id`, `stage_id`)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT `fk_rvem_membership` FOREIGN KEY (`community_id`, `voter_user_id`)
    REFERENCES `user_community_status` (`community_id`, `user_id`)
    ON UPDATE RESTRICT ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
