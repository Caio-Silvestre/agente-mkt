# Context — domínio de dados de marketing

Documentação das tabelas, colunas e fluxos que alimentam o CRM e as dashboards.

**Índice geral:** [../SUMARIO.md](../SUMARIO.md)  
**Regras do agente:** [compartilhado/regras-agente.md](./compartilhado/regras-agente.md)

## Estrutura

| Pasta | Conteúdo |
|-------|----------|
| [compartilhado/](./compartilhado/) | Recursos dos dois funis: chat, propostas, vendas, users |
| [lex/](./lex/) | Lead Lex — captação de vendedores |
| [cliente/](./cliente/) | Lead Cliente — captação de consumidor |

---

## Compartilhado

| Arquivo | Entidade |
|---------|----------|
| [tipos-de-leads.md](./compartilhado/tipos-de-leads.md) | Visão geral schema `leads` |
| [lex-vs-clientes.md](./compartilhado/lex-vs-clientes.md) | Lead Lex vs Lead Cliente |
| [regras-agente.md](./compartilhado/regras-agente.md) | **Obrigatório:** desambiguar “lead” |
| [chat_messages.md](./compartilhado/chat_messages.md) | `leads.chat_messages` |
| [public.users.md](./compartilhado/public.users.md) | `public.users` |
| [propostas.md](./compartilhado/propostas.md) | `public.propostas` |
| [vendas.md](./compartilhado/vendas.md) | `public.vendas` |
| [auditoria-mudancas-v2.md](./compartilhado/auditoria-mudancas-v2.md) | Por que números mudaram na v2 |
| [_template-tabela.md](./compartilhado/_template-tabela.md) | Modelo para novas tabelas |

## Lead Lex

| Arquivo | Entidade |
|---------|----------|
| [consultores_lex.md](./lex/consultores_lex.md) | `leads.consultores_lex` |
| [kpis-lex-dashboard.md](./lex/kpis-lex-dashboard.md) | KPIs dashboard Lex |
| [match-kpis-lex.txt](./lex/match-kpis-lex.txt) | Match detalhado por KPI |
| [desempenho-lex-pos-cadastro.md](./lex/desempenho-lex-pos-cadastro.md) | Funil lead → venda |
| [queries-canonicas-lex.md](./lex/queries-canonicas-lex.md) | Tempos padrão Lex |

## Lead Cliente

| Arquivo | Entidade |
|---------|----------|
| [fluxo-lp-clientes.md](./cliente/fluxo-lp-clientes.md) | LP cliente: Lex vs Self Sale |
| [clientes.md](./cliente/clientes.md) | `leads.clientes` |
| [clientes_contatos.md](./cliente/clientes_contatos.md) | Pré-form self sale |
| [public.clientes.md](./cliente/public.clientes.md) | CRM assinados |
| [kpis-clientes-dashboard.md](./cliente/kpis-clientes-dashboard.md) | KPIs dashboard cliente |
| [match-kpis-clientes.txt](./cliente/match-kpis-clientes.txt) | Match detalhado por KPI |
| [desempenho-lead-cliente.md](./cliente/desempenho-lead-cliente.md) | Funil cliente |
| [ligacao-lead-cliente-conversao.md](./cliente/ligacao-lead-cliente-conversao.md) | Lead → proposta → venda |
| [queries-canonicas-clientes.md](./cliente/queries-canonicas-clientes.md) | Tempos cliente |

## Mapas de KPIs (resumo visual)

[docs/mapas-kpis/lex.md](../docs/mapas-kpis/lex.md) | [docs/mapas-kpis/clientes.md](../docs/mapas-kpis/clientes.md)
