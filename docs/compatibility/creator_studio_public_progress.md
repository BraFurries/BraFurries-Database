# Creator Studio: filas, fila pública e avisos no Discord

Migration `V20261230_004__creator_studio_public_progress.sql`. Só acrescenta: quatro tabelas vazias e duas colunas.

## O que muda
- `creator_studio_queues` e `creator_studio_commissions.queue_id`: filas separadas do artista. `NULL` é a fila principal.
- `creator_studio_order_sharing.public_mode`: como o pedido aparece em público (`NAME`, `ANONYMOUS`, `HIDDEN`).
- `creator_studio_public_queues`: página pública da fila, desligada até o artista ligar.
- `creator_studio_discord_notices`: canal, webhook e escolhas dos avisos. Token e endereço do webhook nunca são gravados.
- `creator_studio_pending_notices`: pedido que mudou e ainda não foi anunciado.

## Privacidade
Em público só saem o nome do pedido (ou "Anônimo" e o tipo de arte), a etapa, a fila e o dia em que ficou pronto. Cliente cadastrado, prazo, descrição, anotações e referências nunca saem.

## Ordem
Migration, API, Front. A API atual ignora tudo. **Exceção:** com avisos pendentes, voltar para uma API anterior faz a limpeza por prazo falhar nesses pedidos; ela roda em transação e não apaga nada pela metade. A API nova não funciona sem a migration.

## Recuperação
Voltar a API e o Front. As tabelas e colunas podem ficar. O DDL da MariaDB não tem rollback transacional; se a migration parar no meio, conferir o que existe antes de repetir.

## Conferência depois de aplicar
```sql
SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN
  ('creator_studio_queues','creator_studio_public_queues','creator_studio_discord_notices','creator_studio_pending_notices'); -- 4
SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE()
  AND ((TABLE_NAME='creator_studio_commissions' AND COLUMN_NAME='queue_id')
    OR (TABLE_NAME='creator_studio_order_sharing' AND COLUMN_NAME='public_mode')); -- 2
```
