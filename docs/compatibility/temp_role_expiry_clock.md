# Cargos temporários: prazo padronizado em UTC

Duas migrations, com o deploy do Coddy no meio:

1. `V20261223_003__temp_role_expiry_clock.sql` (expand only, sem DML): `user_temp_roles.expiry_clock`. `NULL` = relógio pela origem, como sempre foi (LEGACY: horário de Brasília, UTC−3 fixo, gravado pelo `assignTempRole` do Coddy; MANUAL: UTC). `'UTC'` = UTC.
2. Deploy do Coddy que grava sempre em UTC com `expiry_clock='UTC'` e lê cada linha pelo seu relógio; API lê do mesmo jeito.
3. `V20261223_004__temp_role_expiry_utc.sql` (DML, idempotente): converte as linhas LEGACY sem marcação (+3 horas) e marca as MANUAL. **Só depois do passo 2**: um Coddy antigo gravaria horário local em linhas já convertidas.

Coddy/API antigos ignoram a coluna. Depois do passo 3 todas as linhas estão em UTC; a coluna pode ser simplificada no futuro.
