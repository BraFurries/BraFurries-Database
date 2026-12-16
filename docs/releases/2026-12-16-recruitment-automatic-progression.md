# Progressão automática do recrutamento — 16/12/2026

**Status: aplicação manual informada pelo mantenedor em 16/12/2026.**

Migrations, nesta ordem:

1. `V20261215_001__recruitment_system_decision_author.sql`
2. `V20261215_002__community_audit_system_author.sql`
3. `V20261215_003__create_recruitment_vote_electorates.sql`
4. `V20261216_001__create_recruitment_stage_deciders.sql`

## Evidência

- Flyway em banco descartável: aprovado no CI com as quatro migrations combinadas.
- Produção: execução manual declarada pelo mantenedor. A saída da conferência
  pós-aplicação não foi anexada a este registro.
- Aplicação manual não cria histórico Flyway; não executar baseline, repair ou migrate genérico.

## Conferência pós-aplicação (somente leitura)

Devem existir as tabelas `recruitment_vote_electorates`,
`recruitment_vote_electorate_members` e `recruitment_stage_deciders`, e as colunas
`recruitment_stage_decisions.decision_actor_type` e `community_audit_log.actor_type`.

## Recuperação

As mudanças são aditivas e a API anterior continua compatível por usar o padrão `HUMAN`.
Para desativar o comportamento novo, remover as flags de recrutamento da API.
Não desfazer o DDL sem revisão: pode haver linhas com autoria `SYSTEM`.
