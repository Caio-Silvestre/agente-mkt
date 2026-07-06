# SQL — exemplos e regras

Queries derivadas das dashboards de marketing (Node-RED / CRM).

**Índice geral:** [../SUMARIO.md](../SUMARIO.md)  
**Auditoria KPI a KPI:** [auditoria/](../docs/auditoria/README.md)

## Estrutura

| Pasta | Conteúdo |
|-------|----------|
| [compartilhado/](./compartilhado/) | Chat, users → vendas |
| [lex/](./lex/) | Regras e DBeaver Lead Lex |
| [cliente/](./cliente/) | Regras e DBeaver Lead Cliente |
| [auditoria/](./auditoria/lex/) | Validação individual por KPI |

## Compartilhado

| Arquivo | Objetivo |
|---------|----------|
| [regra-chat-escopo.sql](./compartilhado/regra-chat-escopo.sql) | Chat só via Lex ou Clientes |
| [regra-chat-atendimento.sql](./compartilhado/regra-chat-atendimento.sql) | lead_falou, lex_interagiu |
| [regra-user-vendas-propostas.sql](./compartilhado/regra-user-vendas-propostas.sql) | users → propostas → vendas |

## Lead Lex

| Arquivo | Objetivo |
|---------|----------|
| [regra-lex-lead-dedup-key.sql](./lex/regra-lex-lead-dedup-key.sql) | Chave `lead_dedup_key` |
| [regra-lex-deduplicacao.sql](./lex/regra-lex-deduplicacao.sql) | DISTINCT ON DESC |
| [regra-lex-join-users.sql](./lex/regra-lex-join-users.sql) | Join → `public.users` |
| [regra-lex-cadastro-app.sql](./lex/regra-lex-cadastro-app.sql) | Cadastro = `users` |
| [dash-kpis-lex-consultores.sql](./lex/dash-kpis-lex-consultores.sql) | Índice KPIs Lex |
| [dash-kpis-lex-dbeaver.sql](./lex/dash-kpis-lex-dbeaver.sql) | JSON completo DBeaver |
| [dash-kpis-lex-dbeaver-resumo.sql](./lex/dash-kpis-lex-dbeaver-resumo.sql) | Tabela resumo |
| [queries-canonicas-lex.sql](./lex/queries-canonicas-lex.sql) | Tempos Lex (Q1–Q8) |
| [_obsoleto/regra-lex-email-key.sql](./lex/_obsoleto/regra-lex-email-key.sql) | **Legado** — só e-mail |

## Lead Cliente

| Arquivo | Objetivo |
|---------|----------|
| [regra-cliente-lead-unificacao.sql](./cliente/regra-cliente-lead-unificacao.sql) | Base clientes + contatos |
| [regra-cliente-match-proposta-venda.sql](./cliente/regra-cliente-match-proposta-venda.sql) | Match CPF/cep/email |
| [dash-kpis-clientes.sql](./cliente/dash-kpis-clientes.sql) | Índice KPIs cliente |
| [dash-kpis-clientes-dbeaver-diagnostico.sql](./cliente/dash-kpis-clientes-dbeaver-diagnostico.sql) | Diagnóstico (rode primeiro) |
| [dash-kpis-clientes-dbeaver.sql](./cliente/dash-kpis-clientes-dbeaver.sql) | JSON completo v2 |
| [dash-kpis-clientes-dbeaver-resumo.sql](./cliente/dash-kpis-clientes-dbeaver-resumo.sql) | Tabela resumo |
| [lista-lead-clientes-dbeaver.sql](./cliente/lista-lead-clientes-dbeaver.sql) | Lista JSON |
| [queries-canonicas-clientes.sql](./cliente/queries-canonicas-clientes.sql) | Tempo lead → venda |

## Node-RED

| Funil | Scripts |
|-------|---------|
| Cliente (produção) | [../NodeRED/cliente/](../NodeRED/cliente/) |
| Lex (experimental) | [../NodeRED/lex/experimental/](../NodeRED/lex/experimental/) |

Modelo: [_template-regra.sql](./_template-regra.sql)
