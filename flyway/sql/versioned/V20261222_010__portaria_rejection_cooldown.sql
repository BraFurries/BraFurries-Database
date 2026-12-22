-- Portaria: wait time before a member can send a new entry form after a staff
-- rejection (BraFurries-Discord#12). Expand only, OFF by default, no backfill.
-- API owns the configuration (site, Portaria > Entrada); Coddy enforces it from
-- the latest manual rejection in form_decisions.decided_at, so it survives
-- restarts without a new per-member table. Automatic rejections (bot) don't count.
ALTER TABLE `portaria_base_config`
  ADD COLUMN `cooldown_reprovacao_ativo` TINYINT(1) NOT NULL DEFAULT 0
    AFTER `idade_minima_conta_ficha_dias`,
  ADD COLUMN `cooldown_reprovacao_horas` INT(11) NOT NULL DEFAULT 24
    AFTER `cooldown_reprovacao_ativo`,
  ADD CONSTRAINT `ck_pbc_cooldown_reprovacao_ativo`
    CHECK (`cooldown_reprovacao_ativo` IN (0, 1)),
  ADD CONSTRAINT `ck_pbc_cooldown_reprovacao_horas`
    CHECK (`cooldown_reprovacao_horas` BETWEEN 1 AND 720);
