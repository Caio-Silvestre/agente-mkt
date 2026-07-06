# Tipos de leads — visão geral

## Negócio

Dois funis no schema `leads`:

1. **Lead Lex** — virar vendedor.
2. **Lead Cliente** — contratar energia solar.

Comparação: **[lex-vs-clientes.md](./lex-vs-clientes.md)** | Agente: **[regras-agente.md](./regras-agente.md)**

---

## Lead Lex (documentado)

| Tabela / doc      | Conteúdo                                                    |
| ----------------- | ----------------------------------------------------------- |
| `consultores_lex` | [consultores_lex.md](../lex/consultores_lex.md)             |
| `public.users`    | [public.users.md](./public.users.md)                        |
| KPIs              | [kpis-lex-dashboard.md](../lex/kpis-lex-dashboard.md)       |
| Tempos            | [queries-canonicas-lex.md](../lex/queries-canonicas-lex.md) |

---

## Lead Cliente (documentado)

| Tabela / doc            | Conteúdo                                                                  |
| ----------------------- | ------------------------------------------------------------------------- |
| Fluxo LP                | [fluxo-lp-clientes.md](../cliente/fluxo-lp-clientes.md)                   |
| `clientes`              | [clientes.md](../cliente/clientes.md)                                     |
| `clientes_contatos`     | [clientes_contatos.md](../cliente/clientes_contatos.md)                   |
| `public.clientes` (CRM) | [public.clientes.md](../cliente/public.clientes.md)                       |
| KPIs                    | [kpis-clientes-dashboard.md](../cliente/kpis-clientes-dashboard.md)       |
| Desempenho              | [desempenho-lead-cliente.md](../cliente/desempenho-lead-cliente.md)       |
| Tempos                  | [queries-canonicas-clientes.md](../cliente/queries-canonicas-clientes.md) |

**Coortes:** `lex` (chat ou `origem <> 'LP'`) vs `self_sale` (sem chat e `origem = 'LP'`).

---

## Compartilhado

| Recurso                | Doc                                                      |
| ---------------------- | -------------------------------------------------------- |
| `chat_messages`        | [chat_messages.md](./chat_messages.md)                   |
| `propostas` / `vendas` | [propostas.md](./propostas.md), [vendas.md](./vendas.md) |
