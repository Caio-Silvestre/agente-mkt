# Desempenho Lex pós-cadastro

## Resposta direta

**Sim** — com `users` + `propostas` + `vendas` dá para medir desempenho **depois** que o lead virou vendedor, desde que o casamento lead → user seja confiável.

Ainda **não** fecha sozinho todo o pedido de Growth (ROI de campanha, tempo até 1ª venda, cohort por UTM) sem cruzar UTMs do lead e métricas temporais.

## Cadeia de dados

```text
leads.consultores_lex
    → (email | branchio_code)
public.users  (datacadastro = cadastro)
    → users.codigo
public.propostas  (codigovendedor)
    → codigoproposta, venda = true
public.vendas  (codigovendedor, codigoproposta)
    → status <> CANCELADO | status = LIBERADA
```

## O que conseguimos responder

| Pergunta | Como |
|----------|------|
| Lead virou Lex? | `users` match |
| Lex gerou propostas? | `COUNT` em `propostas` por `codigovendedor` |
| Proposta virou venda? | `propostas.venda = true` + linha em `vendas` |
| Quantas vendas do Lex? | `vendas` não canceladas |
| Vendas “de verdade” (faturando)? | `status = 'LIBERADA'` |
| Vendas atribuíveis a lead de MKT? | KPI `vendasDeLeads` (lead histórico → user → venda após `lead_created_at`) |
| Lex tem gestor? | `superior_imediato <> 'Lex00000'` |

## Tempo entre etapas

Queries canônicas: [queries-canonicas-lex.md](./queries-canonicas-lex.md) — `SQL/queries-canonicas-lex.sql` (Q7 = todas as latências por lead).

## O que ainda exige trabalho extra

| Pergunta | Lacuna |
|----------|--------|
| Performance por `utm_campaign` com mediana | Q8 no SQL canônico + validar cobertura UTM |
| Receita / ticket médio | `valorvenda` é text — normalizar cast |
| Comparar com investimento em mídia | Tabela de spend / ads |
| Lead sem user mas com vendas? | Não — precisa match |

## Métricas sugeridas para Growth

| Métrica | Numerador | Denominador |
|---------|-----------|-------------|
| Taxa cadastro → proposta | Lex com ≥1 proposta | Lex cadastrados |
| Taxa proposta → venda | `propostas.venda = true` | Propostas |
| Taxa cadastro → venda liberada | Lex com venda LIBERADA | Lex cadastrados |
| Vendas por Lex ativo | `COUNT` vendas não canceladas | Lex com venda |

## SQL

- `SQL/regra-user-vendas-propostas.sql`
- `SQL/queries-canonicas-lex.sql`
