# Queries canônicas — Lead Cliente

SQL: [queries-canonicas-clientes.sql](../SQL/queries-canonicas-clientes.sql)

## Qual data usar?

| Pergunta | Início | Fim |
|----------|--------|-----|
| Tempo do **lead até a venda** | `leads.clientes.created_at` (lead canônico) | `propostas.datavenda` *(negócio)* ou `vendas.created_at` |
| Tempo até **1ª proposta** | `created_at` do lead | `MIN(propostas.created_at)` após match |
| Só **venda liberada** | lead `created_at` | `vendas` com `LIBERADA` / `LIBERADO` |

Confirmar com o time se `datavenda` ou `vendas.created_at` é a âncora oficial — podem divergir.

## Pré-requisitos

1. Unificar base — [regra-cliente-lead-unificacao](../SQL/regra-cliente-lead-unificacao.sql)
2. Match proposta/venda — [regra-cliente-match-proposta-venda](../SQL/regra-cliente-match-proposta-venda.sql)
3. Filtrar coorte (`lex` vs `self_sale`) quando a pergunta pedir

## Extra — venda atribuída a Lead Lex?

`vendas.codigovendedor` → `public.users.codigo` → opcional match em `leads.consultores_lex` (vendedor também foi lead de captação Lex).

Não confundir **Lead Cliente** (consumidor) com **Lead Lex** (vendedor).
