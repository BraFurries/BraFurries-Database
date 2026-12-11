# Fornecedor opcional em lotes comerciais — 11/12/2026

**Status: candidato, não aplicado em produção.**

Migration: `flyway/sql/versioned/V20261211_001__commerce_optional_lot_supplier.sql`.
Altera somente a nulabilidade de supplier_id; preserva FK, índice, dados, estoque, custos e vendas.
O domínio permanece exclusivo da BraFurries; sem alteração nas permissões.

## Pré-flight (somente leitura)

```sql
SELECT DATABASE(), VERSION();
SHOW CREATE TABLE commerce_production_batches;
SELECT COUNT(*) AS lotes, SUM(quantity) AS unidades, SUM(sold_quantity) AS vendidas,
       SUM(total_cost) AS custo, SUM(supplier_id IS NULL) AS sem_fornecedor
FROM commerce_production_batches;
```

Esperado: supplier_id BIGINT UNSIGNED NOT NULL, FK fk_cpb_supplier para commerce_suppliers(id),
nenhum lote sem fornecedor. Confirmar backup recuperável, espaço e janela de lock de metadados.
Não aplicar se houver divergência ou deploy concorrente.

## Aplicação e pós-flight

Após CI e revisão, operador autorizado aplica exatamente a migration versionada.
Produção não possui baseline Flyway adotado; não executar baseline, repair, clean ou migrate genérico.
Repetir o pré-flight; supplier_id deve permitir NULL, FK e índice devem permanecer,
contagens/custos/estoque devem ser iguais (sem gravações concorrentes).

## Rollout e recuperação

Banco primeiro, API compatível com NULL (LEFT JOIN e correções null-safe), depois Front.
A API antiga não lista lotes sem fornecedor; não criar nenhum lote NULL até a API nova estar saudável.
Depois de criar lotes NULL, não retornar à API antiga nem restaurar NOT NULL sem regularizar
os dados. Não inventar fornecedores. Em falha, interromper rollout, manter os dados e corrigir
para frente. Venda avulsa, origem de estoque e regularização coletiva são etapas separadas.

A execução real e as evidências serão registradas após a operação.
