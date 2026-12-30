# Creator Studio: ordem da fila

`V20261231_001` acrescenta `creator_studio_commissions.queue_order` (nula).

- Ordenação da API: `queue_order IS NULL, queue_order, requested_on, id`, dentro de cada fila.
- `NULL` em todos os pedidos existentes: nada muda de lugar.
- A API anterior ignora a coluna e continua funcionando. Aplicar antes da API que a usa.
- `requested_on` continua sendo a data real do pedido, que o cliente vê. Nunca é alterada para ordenar.
