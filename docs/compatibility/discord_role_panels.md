# Painéis de cargos (botão ou menu)

Migration: `V20261223_006__discord_role_panels.sql` (expand only: duas tabelas novas e vazias). Aplicar depois da `V20261223_005`.

- `discord_role_panels`: painel por servidor (canal, título, descrição, estilo `BUTTONS`/`SELECT`, `max_choices` NULL = vários / 1 = só um / N = até N, cargo exigido e nível mínimo opcionais). A API grava e incrementa `desired_revision`; o Coddy publica/edita a mensagem e grava `message_id` e `applied_revision`. Remoção = `deleted_at`, mantido até o Coddy apagar a mensagem.
- `discord_role_panel_options`: um cargo por opção, posição 0..24 (limite do Discord).
- Horários em UTC, gravados explicitamente (sem default do relógio do banco).
- Ordem: Database → Coddy → API → Front. Coddy/API antigos ignoram as tabelas.
