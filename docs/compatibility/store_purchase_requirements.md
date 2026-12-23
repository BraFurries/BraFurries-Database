# Loja: requisitos para comprar (nível e cargo)

Migration: `V20261223_002__store_purchase_requirements.sql` (expand only, no DML). Apply after `V20261223_001`.

- `community_store.required_min_level` (1..1000): nível de XP no servidor da compra (`user_level` é por servidor).
- `community_store.required_role_guild_id` / `required_role_id` / `required_role_name`: cargo exigido. O item só pode ser comprado no servidor desse cargo, por quem tem o cargo. O nome fica para exibição se o cargo for apagado.
- Tudo NULL = sem requisito (todos os itens existentes). CHECKs com `IS NOT NULL` explícito.
- Writer: API (editor da loja). Reader: Coddy (`/eco loja`, `/eco comprar`). Coddy/API antigos ignoram as colunas, ou seja, não aplicam o requisito: publique o Coddy antes de cadastrar itens com requisito.
