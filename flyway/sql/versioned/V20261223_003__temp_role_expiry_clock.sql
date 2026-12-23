-- Expand only, no DML. Step 1 of standardizing user_temp_roles.expiring_date on UTC.
--
-- Until now the clock depended on the writer:
--   * MANUAL grants (API panel, store, raffles): UTC;
--   * LEGACY grants (Coddy assignTempRole: birthday, bump, Portaria,
--     /cargo-temporario): America/Sao_Paulo wall time (fixed UTC-3).
-- expiry_clock records the clock of each row so readers never guess:
--   NULL  = by origin, exactly as before (LEGACY: UTC-3, MANUAL: UTC);
--   'UTC' = expiring_date is UTC.
-- Coddy writes 'UTC' from this release on; V20261223_004 converts the old
-- LEGACY rows after that deploy, so there is no window with a wrong reading.
ALTER TABLE `user_temp_roles`
  ADD COLUMN `expiry_clock` VARCHAR(5) NULL DEFAULT NULL AFTER `expiring_date`,
  ADD CONSTRAINT `ck_utr_expiry_clock` CHECK (`expiry_clock` IS NULL OR `expiry_clock` = 'UTC');
