-- Expand only. Explicit confirmation of Discord roles with administrative
-- permissions on team role links (V20261222_002, already applied). Existing
-- links keep is_sensitive=0; Coddy re-checks the live permissions and never
-- grants a sensitive Discord role through an unconfirmed link.
--
-- The confirmer column is FK SET NULL (never blocks an identity merge), which
-- MariaDB forbids inside a CHECK; the API always writes it with the timestamp
-- and the authorship is also kept in community_audit_log.
ALTER TABLE `community_team_role_discord_roles`
  ADD COLUMN `is_sensitive` TINYINT(1) NOT NULL DEFAULT 0 AFTER `discord_role_id`,
  ADD COLUMN `sensitive_confirmed_at` DATETIME(6) NULL AFTER `is_sensitive`,
  ADD COLUMN `sensitive_confirmed_by_user_id` INT(11) NULL AFTER `sensitive_confirmed_at`,
  ADD CONSTRAINT `fk_ctrdr_sensitive_confirmer` FOREIGN KEY (`sensitive_confirmed_by_user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE SET NULL,
  ADD CONSTRAINT `ck_ctrdr_sensitive` CHECK (`is_sensitive` IN (0, 1)
    AND ((`is_sensitive` = 0 AND `sensitive_confirmed_at` IS NULL)
      OR (`is_sensitive` = 1 AND `sensitive_confirmed_at` IS NOT NULL)));
