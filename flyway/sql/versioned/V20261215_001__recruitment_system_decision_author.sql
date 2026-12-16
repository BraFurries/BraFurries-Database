-- Expand only: existing decisions and old writers retain HUMAN authorship.
-- System decisions are limited to deterministic sources; overrides remain human.
-- Keep all existing tenant, stage, actor and objective-attempt foreign keys.
ALTER TABLE `recruitment_stage_decisions`
  MODIFY COLUMN `decided_by_user_id` INT(11) NULL,
  ADD COLUMN `decision_actor_type` VARCHAR(8) NOT NULL DEFAULT 'HUMAN',
  ADD CONSTRAINT `ck_rsd_actor_type` CHECK (
    (`decision_actor_type` = 'HUMAN' AND `decided_by_user_id` IS NOT NULL)
    OR
    (`decision_actor_type` = 'SYSTEM' AND `decided_by_user_id` IS NULL
      AND `decision_source` IN ('OBJECTIVE_GRADE','VOTE_MAJORITY','VOTE_TIE_REJECT'))
  );
