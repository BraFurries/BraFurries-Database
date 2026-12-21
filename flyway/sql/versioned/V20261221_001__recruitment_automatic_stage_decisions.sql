-- Expand only. Automatic stage decisions: reviewer verdict, second exam threshold and
-- deterministic system sources. No DML, no backfill: existing rows and policies keep
-- their meaning (NULL verdict, NULL approval threshold = rigid cut).

-- A reviewer may state APPROVE/REJECT with the assessment. NULL = no verdict given
-- (legacy rows and score-only stages). Never a stage decision by itself.
ALTER TABLE `recruitment_stage_assessments`
  ADD COLUMN `verdict` VARCHAR(7) NULL,
  ADD CONSTRAINT `ck_rsa_verdict` CHECK (`verdict` IS NULL OR `verdict` IN ('APPROVE','REJECT'));

-- Exam grade bands. passing_percentage stays the cut-off (below it = reject).
-- auto_approve_percentage NULL = rigid cut (>= cut approves). When set, scores in
-- [passing_percentage, auto_approve_percentage) wait for a decider.
ALTER TABLE `recruitment_stage_attempt_policies`
  ADD COLUMN `auto_approve_percentage` DECIMAL(5,2) NULL,
  ADD CONSTRAINT `ck_rsap_auto_approve` CHECK (
    `auto_approve_percentage` IS NULL
    OR (`passing_percentage` IS NOT NULL
        AND `auto_approve_percentage` > `passing_percentage`
        AND `auto_approve_percentage` <= 100.00)
  );

-- Deterministic system sources. Overrides (VOTE_TIE_OVERRIDE, MANUAL) stay human.
ALTER TABLE `recruitment_stage_decisions`
  DROP CONSTRAINT `ck_rsd_actor_type`,
  DROP CONSTRAINT `ck_rsd_source`,
  ADD CONSTRAINT `ck_rsd_source` CHECK
    (`decision_source` IN
      ('MANUAL','VOTE_MAJORITY','VOTE_TIE_REJECT','VOTE_TIE_OVERRIDE','OBJECTIVE_GRADE',
       'SCORE_THRESHOLD','REVIEWER_VERDICT','REVIEWER_QUORUM')),
  ADD CONSTRAINT `ck_rsd_actor_type` CHECK (
    (`decision_actor_type` = 'HUMAN' AND `decided_by_user_id` IS NOT NULL)
    OR
    (`decision_actor_type` = 'SYSTEM' AND `decided_by_user_id` IS NULL
      AND `decision_source` IN ('OBJECTIVE_GRADE','VOTE_MAJORITY','VOTE_TIE_REJECT',
        'SCORE_THRESHOLD','REVIEWER_VERDICT','REVIEWER_QUORUM'))
  );
