# Creator Studio: código do cliente

Migration `V20261230_003__creator_studio_client_codes.sql`. Só cria uma tabela, vazia.

## O que muda
`creator_studio_client_codes`: código de uso único que o artista manda ao cliente. Quem usa primeiro fica vinculado em `creator_studio_client_accounts`, e a API apaga o código na mesma transação. Substitui a confirmação pelo artista.

## Privacidade
- O código fica legível para o artista copiar de novo. Não deve ir para log.
- O nome do cliente nunca faz parte do código nem é mostrado a quem usa.
- O código some quando um pedido troca de cliente, quando o link é cancelado e com o último pedido daquele nome.

## Ordem
Migration, API, Front. A API atual ignora a tabela. A API nova não funciona sem ela.

## Recuperação
Voltar a API e o Front. A tabela pode ficar. Linhas `PENDING` antigas continuam em `creator_studio_client_accounts` e não dão acesso a nada.

## Conferência depois de aplicar
```sql
SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE()
  AND TABLE_NAME='creator_studio_client_codes'; -- 1
```
