# SQL — exemplos e regras

Queries derivadas das dashboards de marketing (Node-RED / CRM). Cada arquivo deve ser **autocontido** e comentado.

**Índice geral do repositório:** [../SUMARIO.md](../SUMARIO.md)

## Convenções

- Nome do arquivo: `regra-<tema>.sql` ou `dash-<nome-dashboard>.sql`
- No topo do arquivo: objetivo, tabelas usadas, premissas e link para o `.md` em `Context/` quando existir
- Preferir CTEs nomeadas para etapas de negócio (ex.: `leads_unificados`, `match_proposta`)

## Índice de regras (preencher conforme forem adicionadas)

| Arquivo | Regra / objetivo |
|---------|------------------|
| [regra-lex-lead-dedup-key.sql](./regra-lex-lead-dedup-key.sql) | Chave `lead_dedup_key` (e-mail ou branchio) |
| [regra-lex-email-key.sql](./regra-lex-email-key.sql) | Legado Node-RED (só e-mail) |
| [regra-lex-deduplicacao.sql](./regra-lex-deduplicacao.sql) | DISTINCT ON (funil vs chat) |
| [regra-lex-join-users.sql](./regra-lex-join-users.sql) | Join LATERAL `consultores_lex` → `users` |
| [regra-lex-cadastro-app.sql](./regra-lex-cadastro-app.sql) | Cadastro = `users` (não `register_app`) |
| [dash-kpis-lex-consultores.sql](./dash-kpis-lex-consultores.sql) | Índice KPIs dashboard Lex |
| [regra-chat-escopo.sql](./regra-chat-escopo.sql) | Chat só via Lex ou Clientes |
| [regra-chat-atendimento.sql](./regra-chat-atendimento.sql) | lead_falou, lex_interagiu, sistema |
| [regra-user-vendas-propostas.sql](./regra-user-vendas-propostas.sql) | users → propostas → vendas |
| [queries-canonicas-lex.sql](./queries-canonicas-lex.sql) | **Canônicas Lex** (Q7 completa) |
| [regra-cliente-lead-unificacao.sql](./regra-cliente-lead-unificacao.sql) | Base clientes + contatos |
| [regra-cliente-match-proposta-venda.sql](./regra-cliente-match-proposta-venda.sql) | Match proposta/venda |
| [dash-kpis-clientes.sql](./dash-kpis-clientes.sql) | Índice KPIs cliente |
| [queries-canonicas-clientes.sql](./queries-canonicas-clientes.sql) | **Canônicas Cliente** (tempo → venda) |
| *(aguardando material)* | Unificação leads clientes |
| *(aguardando material)* | Lead cliente ↔ proposta / venda |
