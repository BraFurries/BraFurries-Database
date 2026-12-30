# Creator Studio: acompanhamento pelo cliente

Migration `V20261230_002__creator_studio_client_tracking.sql`. Só cria três tabelas, vazias.

## O que muda
- `creator_studio_sharing_defaults`: o que o artista mostra por padrão. Sem linha: etapas sim, prazo e posição na fila não.
- `creator_studio_order_sharing`: link privado e escolhas de um pedido. `NULL` em `show_*` segue o padrão do artista.
- `creator_studio_client_accounts`: conta que pediu para acompanhar um cliente (`PENDING`) ou que o artista confirmou (`LINKED`).

## Privacidade
- O segredo do link fica legível para o artista copiar o mesmo link de novo. Ele abre menos do que o banco já guarda sobre o mesmo pedido. Não deve ir para log.
- O cliente é o nome escrito no pedido. O vínculo é apagado com o último pedido daquele nome e nunca passa sozinho para outro nome.
- A limpeza por prazo apaga a linha de `creator_studio_order_sharing` antes do pedido (`FOREIGN KEY ... RESTRICT`).

## Ordem
Migration, API, Front. A API atual ignora as tabelas. **Exceção:** com links já criados, voltar para uma API anterior faz a limpeza por prazo falhar nos pedidos que têm linha de compartilhamento; ela não apaga nada pela metade, porque roda em transação. A API nova não funciona sem a migration.

## Recuperação
Voltar a API. As tabelas podem ficar. O DDL da MariaDB não tem rollback transacional; se a migration parar no meio, conferir quais tabelas existem antes de repetir.

## Conferência depois de aplicar
```sql
SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE()
  AND TABLE_NAME IN ('creator_studio_sharing_defaults','creator_studio_order_sharing',
                     'creator_studio_client_accounts'); -- 3
```
