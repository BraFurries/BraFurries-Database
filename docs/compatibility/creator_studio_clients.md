# Creator Studio: anotação de cliente e início do pedido

Migration `V20261230_001__creator_studio_clients_and_start.sql`. Só acrescenta.

## O que muda
- `creator_studio_commissions.started_at`: quando o pedido entrou em produção. `NULL` é "não começou" ou "não sabemos". Pedidos antigos não são preenchidos, porque a data real nunca foi gravada.
- `creator_studio_client_notes`: anotação privada do artista por cliente. O cliente é o nome escrito no pedido, comparado com a mesma collation; não é uma conta.

## Privacidade
A anotação é exportada com os dados do artista e apagada junto com o último pedido do cliente, inclusive na limpeza por prazo.

## Ordem
Migration, API, Front. A API atual ignora a coluna e a tabela. A API nova **não funciona** sem a migration.

## Recuperação
Voltar a API para a versão anterior. A coluna e a tabela podem ficar. O DDL da MariaDB não tem rollback transacional; se a migration parar no meio, conferir qual dos dois comandos foi aplicado antes de repetir.

## Conferência depois de aplicar
```sql
SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE()
  AND TABLE_NAME='creator_studio_commissions' AND COLUMN_NAME='started_at'; -- 1
SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE()
  AND TABLE_NAME='creator_studio_client_notes'; -- 1
```
