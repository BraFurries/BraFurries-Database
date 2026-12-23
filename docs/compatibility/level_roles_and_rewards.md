# Níveis: cargos por nível e recompensas

Migration: `V20261223_005__level_roles_and_rewards.sql` (expand only, no DML). Independent of `V20261223_004`.

- `user_level.rewards_level`: até que nível as recompensas foram acertadas. `NULL` = nunca; o ponto de partida é o nível anterior à próxima mudança, então nada é pago retroativamente. Um Coddy antigo ignora a coluna.
- `guild_level_roles`: cargo por nível mínimo; o membro fica só com o do maior nível atingido. Writer: API (lista) e Coddy (apaga a linha aposentada depois de tirar o cargo de todos).
- `guild_level_rewards`: prêmio num nível (`LEVEL`) ou a cada X níveis (`EVERY`): moedas, cargo temporário e/ou item da loja. Writer: API. Recompensas são arquivadas, não editadas.
- `guild_level_reward_grants`: o que foi entregue; a chave única garante uma entrega por nível. Writer: Coddy.
- Ordem: Database → Coddy → API → Front. O Coddy novo precisa da migration aplicada (grava `rewards_level` ao mudar de nível).
- Recuperação: voltar o Coddy anterior; as tabelas e a coluna podem ficar.
