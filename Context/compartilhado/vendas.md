# public.vendas

## Propósito

Vendas fechadas no funil comercial (pós-proposta). Mede **desempenho do Lex** após cadastro.

## Ligações

```sql
users.codigo = vendas.codigovendedor
propostas.codigoproposta = vendas.codigoproposta
```

**Lead Lex** (desempenho do vendedor): `consultores_lex` → `users` → `vendas.codigovendedor`

**Lead Cliente** (consumidor): match lead → proposta → `vendas` por CPF / `public.clientes` / cep+numero — ver [kpis-clientes-dashboard.md](../cliente/kpis-clientes-dashboard.md)

## Status — regras de negócio

| Regra | Uso |
|-------|-----|
| **Excluir canceladas** | `status IS DISTINCT FROM 'CANCELADO'` (e variantes — validar grafia no banco: `CANCELADO` / `CANCELADA`) |
| **Venda liberada** | `status = 'LIBERADA'` — energia injetando; empresa **faturando** — métrica forte de resultado |
| Outros status | Existem vários; para volume geral usar exclusão de cancelada; para “sucesso operacional” priorizar **LIBERADA** |

### Quando usar cada filtro

| Pergunta de negócio | Filtro sugerido |
|---------------------|-----------------|
| Lex vendeu (qualquer venda válida)? | `status <> 'CANCELADO'` |
| Vendas com receita / operação ativa? | `status = 'LIBERADA'` |
| KPI Node-RED `lexVendendo` / `vendasDeLeads` | Hoje: não cancelada + data após lead |

## Colunas principais

| Coluna | Tipo | Descrição |
|--------|------|-----------|
| `id` | serial4 | PK |
| `codigovenda` | text | NOT NULL |
| `codigovendedor` | text | NOT NULL — `users.codigo` |
| `codigoproposta` | text | NOT NULL — `propostas.codigoproposta` |
| `cpfcnpj` | text | Cliente |
| `uc` | text | Unidade consumidora |
| `status` | text | Default `PENDING`; ver regras acima |
| `valorvenda` | text | Valor |
| `created_at` / `updated_at` | timestamp | Datas |
| `valorfatura`, `energia_injetada`, `desconto`, links de documentos | text | Detalhes operacionais |
| `status_interno` | int4 | Status interno |
| `unico_score` | numeric | Score |

## KPIs Lex existentes (referência)

- **`lexVendendo`:** lead do período cadastrado com venda não cancelada; `propostas.datavenda >= lead.created_at` (sem filtro de mês na venda).
- **`vendasDeLeads`:** `COUNT(DISTINCT codigoproposta)` com `datavenda` no período do dashboard, vinculada ao pool histórico de leads MKT (desde 2025-09-01).

Script: `NodeRED/lex/experimental/kpi-lead-lex.js` (experimental). Evolução Growth: métricas com `status = 'LIBERADA'`.

## SQL relacionado

- `SQL/regra-user-vendas-propostas.sql`
