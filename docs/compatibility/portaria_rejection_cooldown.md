# Portaria: espera após reprovação

Migration: `V20261222_010__portaria_rejection_cooldown.sql` (expand only, no DML).

- `portaria_base_config.cooldown_reprovacao_ativo` TINYINT(1) NOT NULL DEFAULT 0 — OFF keeps today's behavior in every guild.
- `portaria_base_config.cooldown_reprovacao_horas` INT NOT NULL DEFAULT 24, CHECK 1–720.
- Writer: API (`PUT .../portaria/entry`). Reader/enforcer: Coddy, using the latest **manual** rejection (`form_decisions.decided_by` ≠ bot) of a Portaria form for the member in that guild. No per-member state table.
- Compatibility: older API ignores the columns (defaults apply); older Coddy ignores them (no cooldown). Apply the migration before API/Coddy.
