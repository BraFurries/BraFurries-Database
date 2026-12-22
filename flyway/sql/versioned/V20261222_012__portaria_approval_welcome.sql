-- Portaria: custom welcome message posted in a chosen channel when a member is
-- approved with full access (not provisional access). Expand only, OFF by
-- default, no backfill. API owns the settings (site, Portaria > Entrada);
-- Coddy posts the message after the approval finishes. Placeholders such as
-- {membro} are replaced by Coddy.
ALTER TABLE `portaria_base_config`
  ADD COLUMN `boas_vindas_aprovacao_ativa` TINYINT(1) NOT NULL DEFAULT 0
    AFTER `cooldown_reprovacao_horas`,
  ADD COLUMN `boas_vindas_aprovacao_canal_id` BIGINT(20) NULL DEFAULT NULL
    AFTER `boas_vindas_aprovacao_ativa`,
  ADD COLUMN `boas_vindas_aprovacao_mensagem` VARCHAR(1500) NULL DEFAULT NULL
    AFTER `boas_vindas_aprovacao_canal_id`,
  ADD CONSTRAINT `ck_pbc_boas_vindas_aprovacao_ativa`
    CHECK (`boas_vindas_aprovacao_ativa` IN (0, 1)),
  ADD CONSTRAINT `ck_pbc_boas_vindas_aprovacao_shape`
    CHECK (`boas_vindas_aprovacao_ativa` = 0
      OR (`boas_vindas_aprovacao_canal_id` IS NOT NULL AND `boas_vindas_aprovacao_canal_id` > 0
          AND `boas_vindas_aprovacao_mensagem` IS NOT NULL AND CHAR_LENGTH(TRIM(`boas_vindas_aprovacao_mensagem`)) > 0));
