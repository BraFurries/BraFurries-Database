# Economia: cargos na loja (temporário e equipável)

Migration: `V20261223_001__economy_role_items.sql` (expand only, no DML). Apply after `_012`.

- `community_store.service_type` passa a aceitar `EQUIPPABLE_ROLE` além de `TEMPORARY_ROLE`. Forma do equipável: `is_service=0`, `allow_multiple=0`, `service_guild_id`/`service_role_id` preenchidos e `duration` NULL. Itens existentes já satisfazem o novo CHECK.
- Nova tabela `economy_owned_roles`: posse de um cargo equipável por membro (uma por cargo), `equipped` e estado de sincronização (`PENDING`/`PROCESSING`/`APPLIED`/`FAILED`).
- Writers: API (cadastro da loja; equipar pelo site) e Coddy (compra, `/cargos`, reconciliador). Coddy é o único que mexe no Discord.
- `TEMPORARY_ROLE` não muda de schema: o Coddy novo aplica na compra, sem passar pelo inventário. Entradas antigas do inventário continuam utilizáveis.
- API/Coddy antigos ignoram a tabela nova; um API antigo não cadastra `EQUIPPABLE_ROLE`.
