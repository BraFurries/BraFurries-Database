-- Expand only, no DML. Optional requirements to buy a store item.
--   * required_min_level: XP level in the server where the purchase happens
--     (user_level is per server), 1..1000, like raffles.
--   * required_role_*: a role of one server. The item can only be bought in that
--     server, by members who have the role. The name is kept for display when the
--     role is deleted in Discord (same as guild_raffles.required_role_name).
-- NULL everywhere = no requirement, which is how every existing item behaves.
-- IS NOT NULL is explicit: a CHECK that evaluates to NULL would accept the row.
ALTER TABLE `community_store`
  ADD COLUMN `required_min_level` INT(11) NULL DEFAULT NULL AFTER `service_role_id`,
  ADD COLUMN `required_role_guild_id` BIGINT(20) NULL DEFAULT NULL AFTER `required_min_level`,
  ADD COLUMN `required_role_id` BIGINT(20) NULL DEFAULT NULL AFTER `required_role_guild_id`,
  ADD COLUMN `required_role_name` VARCHAR(100) NULL DEFAULT NULL AFTER `required_role_id`,
  ADD CONSTRAINT `ck_cs_required_level` CHECK (`required_min_level` IS NULL OR `required_min_level` BETWEEN 1 AND 1000),
  ADD CONSTRAINT `ck_cs_required_role` CHECK (
    (`required_role_id` IS NULL AND `required_role_guild_id` IS NULL AND `required_role_name` IS NULL)
    OR (`required_role_id` IS NOT NULL AND `required_role_id` > 0
        AND `required_role_guild_id` IS NOT NULL AND `required_role_guild_id` > 0)
  );
