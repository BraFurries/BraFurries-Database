# Economia: recompensa diária (/eco diario)

Migration: `V20261222_011__economy_daily_reward.sql` (expand only, no DML). Apply after `_010`.

- `config_economy.daily_reward_coins` (0 = desligado, padrão), `daily_streak_bonus` (moedas extras por dia seguido), `daily_streak_max_days` (1–365, padrão 7: até onde o bônus cresce).
- `economy_daily_claims`: último resgate e sequência por servidor e conta do Discord; a linha é travada no resgate (nunca paga duas vezes no mesmo dia, mesmo com cliques simultâneos). Dia de São Paulo, calculado pelo Coddy.
- Writers: API (configuração), Coddy (resgates). Older API/Coddy ignore the new columns/table.
