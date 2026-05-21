# Tipos de leads — visão geral

## Negócio

Dois funis no schema `leads`:

1. **Lead Lex** — virar vendedor.
2. **Lead Cliente** — contratar energia solar.

Comparação: **[lex-vs-clientes.md](./lex-vs-clientes.md)** | Agente: **[regras-agente.md](./regras-agente.md)**

---

## Lead Lex (documentado)

| Tabela / doc | Conteúdo |
|--------------|----------|
| `consultores_lex` | [consultores_lex.md](./consultores_lex.md) |
| `public.users` | [public.users.md](./public.users.md) |
| KPIs | [kpis-lex-dashboard.md](./kpis-lex-dashboard.md) |
| Tempos | [queries-canonicas-lex.md](./queries-canonicas-lex.md) |

---

## Lead Cliente (documentado)

| Tabela / doc | Conteúdo |
|--------------|----------|
| Fluxo LP | [fluxo-lp-clientes.md](./fluxo-lp-clientes.md) |
| `clientes` | [clientes.md](./clientes.md) |
| `clientes_contatos` | [clientes_contatos.md](./clientes_contatos.md) |
| `public.clientes` (CRM) | [public.clientes.md](./public.clientes.md) |
| KPIs | [kpis-clientes-dashboard.md](./kpis-clientes-dashboard.md) |
| Desempenho | [desempenho-lead-cliente.md](./desempenho-lead-cliente.md) |
| Tempos | [queries-canonicas-clientes.md](./queries-canonicas-clientes.md) |

**Coortes:** `lex` (`ws_channel_id` preenchido) vs `self_sale` (sem chat).

---

## Compartilhado

| Recurso | Doc |
|---------|-----|
| `chat_messages` | [chat_messages.md](./chat_messages.md) |
| `propostas` / `vendas` | [propostas.md](./propostas.md), [vendas.md](./vendas.md) |
