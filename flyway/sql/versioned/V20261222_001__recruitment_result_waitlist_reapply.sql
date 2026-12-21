-- Expand only. Final result of an application: waiting list, archiving for a new attempt in
-- the same process, and a per-process cool-down. No DML, no backfill: existing rows keep
-- their meaning (no position, not archived, no cool-down = cannot re-apply on its own).

-- 1) Application states. WAITLISTED keeps an ordered position inside the process; ARCHIVED
--    retires a (rejected) application so the same candidate can apply again.
ALTER TABLE `recruitment_applications`
  ADD COLUMN `waitlist_position` INT(10) UNSIGNED NULL,
  ADD COLUMN `archived_at` DATETIME(6) NULL,
  DROP CONSTRAINT `ck_ra_status`,
  ADD CONSTRAINT `ck_ra_status` CHECK (`status` IN
    ('IN_PROGRESS','ON_HOLD','AWAITING_PUBLICATION','APPROVED','WAITLISTED',
     'REJECTED','WITHDRAWN','CANCELLED','ARCHIVED')),
  ADD CONSTRAINT `ck_ra_waitlist` CHECK (
    (`status` = 'WAITLISTED' AND `waitlist_position` IS NOT NULL)
    OR (`status` <> 'WAITLISTED' AND `waitlist_position` IS NULL)),
  ADD CONSTRAINT `ck_ra_archived` CHECK (
    (`status` = 'ARCHIVED' AND `archived_at` IS NOT NULL)
    OR (`status` <> 'ARCHIVED' AND `archived_at` IS NULL));

-- 2) One *active* application per candidate and process. Archived rows drop out of the
--    uniqueness (NULL never collides), so history is kept and a new attempt is possible.
ALTER TABLE `recruitment_applications`
  ADD COLUMN `active_slot` TINYINT(1)
    GENERATED ALWAYS AS (CASE WHEN `status` = 'ARCHIVED' THEN NULL ELSE 1 END) STORED,
  DROP INDEX `uq_ra_process_candidate`,
  ADD UNIQUE KEY `uq_ra_active_process_candidate`
    (`community_id`, `process_id`, `candidate_user_id`, `active_slot`),
  ADD KEY `idx_ra_waitlist` (`community_id`, `process_id`, `status`, `waitlist_position`);

-- 3) Cool-down before a rejected candidate may try the same process again. NULL = never
--    automatically; a manager can still archive the application on demand.
ALTER TABLE `recruitment_processes`
  ADD COLUMN `reapply_cooldown_days` SMALLINT(5) UNSIGNED NULL,
  ADD CONSTRAINT `ck_rp_reapply_cooldown` CHECK (
    `reapply_cooldown_days` IS NULL OR `reapply_cooldown_days` <= 3650);
