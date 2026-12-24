# Anti-spam do Coddy (V20261224_001)

Migration expansiva: cria `discord_antispam_settings`, `discord_antispam_exemptions` e
`discord_antispam_incidents`, vazias. Nada existente muda.

- **API** grava configuração e exceções (sem linha = módulo desligado) e lê as ocorrências
  recentes para o site.
- **Coddy** lê a configuração com cache curto, detecta flood, repetição, menções em massa e
  convites externos em memória (sem guardar conteúdo), apaga as mensagens, aplica castigo do
  Discord e registra uma ocorrência. As ocorrências das últimas 24 h dobram o castigo quando
  `escalate = 1`. O Coddy apaga ocorrências com mais de 30 dias.
- Exceções: `ROLE` e `CHANNEL` guardam snowflakes; `INVITE` guarda o código de convite de um
  servidor liberado (comparação binária, códigos diferenciam maiúsculas).
- Datas em UTC, gravadas explicitamente.

Ordem de rollout: Database → Coddy → API → Front. Código antigo ignora as tabelas novas.
