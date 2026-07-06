# Desempenho — Lead Cliente pós-captação

## Funil

```text
LP (lex ou self_sale)
  → leads.clientes_contatos (opcional, self sale)
  → leads.clientes
  → [chat lex] opcional
  → public.propostas (match CPF / cep#num / email)
  → propostas.venda = true
  → public.vendas (status)
  → public.clientes (assinado na base)
```

## O que medir

| Pergunta | Como |
|----------|------|
| Leads por coorte? | `self_sale` vs `lex` — [clientes.md](./clientes.md) |
| Gerou proposta? | Match canônico — [kpis-clientes-dashboard](./kpis-clientes-dashboard.md) |
| Virou venda? | `tem_venda` ou `propostas.venda` |
| Venda liberada (lucro)? | `status IN ('LIBERADA','LIBERADO')` |
| Tempo lead → venda? | [queries-canonicas-clientes](./queries-canonicas-clientes.md) |
| Venda feita por ex-Lead Lex? | `codigovendedor` → `users` → `consultores_lex` |

## Diferença de `public.clientes` vs `leads.clientes`

| Tabela | Papel |
|--------|--------|
| `leads.clientes` | Captação MKT (LP) |
| `public.clientes` | Cliente **assinado** no CRM |

## SQL

- `SQL/regra-cliente-match-proposta-venda.sql`
- `SQL/queries-canonicas-clientes.sql`

**Guia completo da ligação lead → proposta → venda:** [ligacao-lead-cliente-conversao.md](./ligacao-lead-cliente-conversao.md)
