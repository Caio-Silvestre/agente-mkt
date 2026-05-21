# Context — domínio de dados de marketing

Documentação das tabelas, colunas e fluxos que alimentam o CRM e as dashboards.

**Índice geral do repositório:** [../SUMARIO.md](../SUMARIO.md)

**Regras do agente (ler primeiro):** [regras-agente.md](./regras-agente.md)

## Convenções

- Um arquivo por **tabela** ou **entidade lógica** (ex.: `leads-clientes.md`, `leads-lex.md`)
- Descrever: propósito, colunas relevantes, como é alimentada (ETL, Node-RED, app, integração), relacionamentos com outras entidades
- Referenciar arquivos em `SQL/` quando houver regra de consulta associada

## Índice de tabelas

| Arquivo | Entidade |
|---------|----------|
| [tipos-de-leads.md](./tipos-de-leads.md) | Visão geral do schema `leads` |
| [lex-vs-clientes.md](./lex-vs-clientes.md) | Lead Lex vs Lead Cliente |
| [consultores_lex.md](./consultores_lex.md) | `leads.consultores_lex` |
| [kpis-lex-dashboard.md](./kpis-lex-dashboard.md) | KPIs Node-RED (Lex) |
| [chat_messages.md](./chat_messages.md) | `leads.chat_messages` |
| [public.users.md](./public.users.md) | `public.users` |
| [propostas.md](./propostas.md) | `public.propostas` |
| [vendas.md](./vendas.md) | `public.vendas` |
| [desempenho-lex-pos-cadastro.md](./desempenho-lex-pos-cadastro.md) | Funil lead Lex → vendas |
| [queries-canonicas-lex.md](./queries-canonicas-lex.md) | Queries padrão Lex |
| [fluxo-lp-clientes.md](./fluxo-lp-clientes.md) | LP Lead Cliente |
| [clientes.md](./clientes.md) | `leads.clientes` |
| [clientes_contatos.md](./clientes_contatos.md) | Self sale — pré-form |
| [public.clientes.md](./public.clientes.md) | CRM assinados |
| [kpis-clientes-dashboard.md](./kpis-clientes-dashboard.md) | KPIs cliente |
| [desempenho-lead-cliente.md](./desempenho-lead-cliente.md) | Funil cliente |
| [queries-canonicas-clientes.md](./queries-canonicas-clientes.md) | Tempos cliente |
| *(em construção)* | `leads.clientes` |
| *(em construção)* | `leads.clientes_contatos` |
| *(em construção)* | `leads.chat_messages` |
