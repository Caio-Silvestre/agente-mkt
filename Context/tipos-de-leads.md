# Tipos de leads — visão geral

## Negócio

A empresa vende **energia solar**. Existem **dois funis de captação** distintos no schema `leads`:

1. **Lead Lex** — quer **virar vendedor** (consultor no APP).
2. **Lead Cliente** — quer **energia solar como cliente final**.

Comparação detalhada: **[lex-vs-clientes.md](./lex-vs-clientes.md)**

> Quando falamos **Lead Lex**, é tudo o que já documentamos em `consultores_lex`, chat Lex, `users`, `propostas` e `vendas` para vendedores.

**Agente:** pergunta só **“lead”** sem tipo → [regras-agente.md](./regras-agente.md) (perguntar Lex vs Cliente antes de SQL).

## Schema `leads`

| Tabela | Funil |
|--------|--------|
| `leads.consultores_lex` | **Lead Lex** |
| `leads.clientes` | **Lead Cliente** *(a documentar)* |
| `leads.clientes_contatos` | Cliente — fluxo **sem chat** *(a documentar)* |
| `leads.chat_messages` | Chat dos **dois** funis — [chat_messages.md](./chat_messages.md) |

## Documentação por entidade

### Lead Lex (completo)

| Arquivo | Conteúdo |
|---------|----------|
| [consultores_lex.md](./consultores_lex.md) | Captação Lex |
| [kpis-lex-dashboard.md](./kpis-lex-dashboard.md) | KPIs Node-RED |
| [public.users.md](./public.users.md) | Vendedor cadastrado |
| [desempenho-lex-pos-cadastro.md](./desempenho-lex-pos-cadastro.md) | Lead → vendas |

### Lead Cliente (pendente)

| Arquivo | Conteúdo |
|---------|----------|
| *(em construção)* | `leads.clientes` |
| *(em construção)* | `leads.clientes_contatos` |

### Compartilhado

| Arquivo | Conteúdo |
|---------|----------|
| [chat_messages.md](./chat_messages.md) | Regras de escopo Lex vs Cliente |
| [propostas.md](./propostas.md) / [vendas.md](./vendas.md) | Funil comercial (cliente final via Lex) |

## Relacionamentos (alto nível)

- **Lead Lex** → `public.users` → `propostas` / `vendas` (desempenho do vendedor).
- **Lead Cliente** → *(a documentar)* ligação com proposta/venda do **consumidor**.
