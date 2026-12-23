-- Step 2 of standardizing user_temp_roles.expiring_date on UTC (after V20261223_003).
-- APPLY ONLY AFTER the Coddy release that writes expiry_clock='UTC' is live:
-- an older Coddy would keep writing UTC-3 wall time into converted rows.
--
-- LEGACY rows without a clock were written by Coddy as America/Sao_Paulo wall
-- time with a fixed UTC-3 offset (core/time_functions.now), independent of the
-- database time zone; +3 hours gives UTC. Each row's value and marker change
-- together, so readers that pick the clock per row stay correct throughout.
-- MANUAL rows were always UTC and only get the marker. Idempotent: rows already
-- marked 'UTC' are not touched. updated_at is kept as is: changing the clock
-- is not a change of the grant (and legacy rows must not gain fictional dates).
UPDATE `user_temp_roles`
SET `expiring_date` = `expiring_date` + INTERVAL 3 HOUR, `expiry_clock` = 'UTC', `updated_at` = `updated_at`
WHERE `grant_source` = 'LEGACY' AND `expiry_clock` IS NULL;

UPDATE `user_temp_roles`
SET `expiry_clock` = 'UTC', `updated_at` = `updated_at`
WHERE `grant_source` = 'MANUAL' AND `expiry_clock` IS NULL;
