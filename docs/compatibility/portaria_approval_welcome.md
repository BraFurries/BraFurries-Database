# Portaria: boas-vindas ao ser aprovado

Migration: `V20261222_012__portaria_approval_welcome.sql` (expand only, no DML). Apply after `_010`.

- `portaria_base_config.boas_vindas_aprovacao_ativa` (0 por padrão), `boas_vindas_aprovacao_canal_id`, `boas_vindas_aprovacao_mensagem` (até 1500). CHECK: ligada exige canal e texto.
- Writer: API (Portaria → Entrada). Reader: Coddy, que publica a mensagem no canal, marcando o membro, depois de uma aprovação com acesso completo (acesso provisório não recebe). Marcadores no texto: `{membro}`, `{nome}`, `{servidor}`.
- Older API/Coddy ignore the columns.
