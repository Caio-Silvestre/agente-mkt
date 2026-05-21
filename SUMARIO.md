# Sumário — base de conhecimento Agente MKT

Guia rápido para humanos e para o agente de IA. Detalhes nos links.

---

## Regra #1 do agente (obrigatória)

Pergunta menciona **“lead”** sem dizer **Lead Lex** ou **Lead Cliente**?

→ **Perguntar ao usuário** qual funil antes de consultar SQL.

| Tipo | Tabela |
|------|--------|
| Lead Lex | `leads.consultores_lex` |
| Lead Cliente | `leads.clientes` (+ `clientes_contatos` no self sale) |

Detalhe: [Context/regras-agente.md](Context/regras-agente.md) — **não assumir Lex por padrão.**

---

## Negócio

- Empresa vende **energia solar**.
- **Lead Lex** = captação de **futuro vendedor** (tudo documentado até aqui em `consultores_lex` + `users` + chat + vendas do Lex).
- **Lead Cliente** = captação de **cliente final** — [fluxo-lp-clientes](Context/fluxo-lp-clientes.md), coortes `lex` / `self_sale`.
- Comparação: [Context/lex-vs-clientes.md](Context/lex-vs-clientes.md)

---

## Tabelas — status da documentação

| Tabela | Status | Documento |
|--------|--------|-----------|
| `leads.consultores_lex` | Documentada | [Context/consultores_lex.md](Context/consultores_lex.md) |
| `leads.chat_messages` | Documentada | [Context/chat_messages.md](Context/chat_messages.md) |
| `leads.clientes` | Documentada | [Context/clientes.md](Context/clientes.md) |
| `leads.clientes_contatos` | Documentada | [Context/clientes_contatos.md](Context/clientes_contatos.md) |
| `public.clientes` (CRM assinados) | Documentada | [Context/public.clientes.md](Context/public.clientes.md) |
| Desempenho Lead Cliente | Guia | [Context/desempenho-lead-cliente.md](Context/desempenho-lead-cliente.md) |
| KPIs dash Cliente | Documentado | [Context/kpis-clientes-dashboard.md](Context/kpis-clientes-dashboard.md) |
| `public.users` | Documentada | [Context/public.users.md](Context/public.users.md) |
| `public.propostas` | Documentada | [Context/propostas.md](Context/propostas.md) |
| `public.vendas` | Documentada | [Context/vendas.md](Context/vendas.md) |
| Desempenho pós-cadastro Lex | Guia | [Context/desempenho-lex-pos-cadastro.md](Context/desempenho-lex-pos-cadastro.md) |

Visão geral do schema: [Context/tipos-de-leads.md](Context/tipos-de-leads.md)

---

## Regras de ouro (decisões já tomadas)

### Leads Lex (`consultores_lex`)

| Tema | Regra |
|------|--------|
| Cadastro oficial | Existência em **`public.users`** (não usar `register_app`) |
| Match lead → user | **`email`** ou **`branchio_code`** apenas |
| 1 lead : 1 user | Sim |
| Ciclo do registro | Insert na LP + update no deeplink via **`branchio_code`** |
| Deduplicação | Chave **`lead_dedup_key`** = e-mail normalizado **ou** `branchio_code` |
| Qual registro fica | **Último** do período (`created_at DESC`) |
| Ordem no pipeline | Dedup do lead **antes** do join com `users` |
| Chat na LP | Usar **`ws_channel_id`**; **não** confiar em `cliente_token` |
| `only_code` | Fluxo “só quero o código” (LP Lex específica) |
| `onboarding_etapa_envio` | Ignorar (descontinuada) |

Expressão da chave: [SQL/regra-lex-lead-dedup-key.sql](SQL/regra-lex-lead-dedup-key.sql)

### Chat (`chat_messages`)

| Tema | Regra |
|------|--------|
| Escopo | **Sempre** partir de `consultores_lex` (Lex) ou **`clientes`** (Cliente) |
| `clientes_contatos` | **Não** — fluxo sem chat |
| `channel_id` | = `ws_channel_id` do lead |
| `token_cliente` preenchido | Mensagem / evento do **lead** |
| `id_lex` preenchido | Mensagem / evento do **consultor** |
| Atendimento real | **Não** basta “Consultor entrou no chat” → usar **`lex_interagiu`** |
| Anexo sem texto | **Conta** como interação |
| Online na dash | **`is_online`** (última msg do canal); `consultor_online` válida, NULL em linhas só do lead |
| Mensagens sistema | Lead/Consultor entrou e saiu (4 textos) — excluir de “falou” / “atendeu” |

### Lead Cliente

| Tema | Regra |
|------|--------|
| Fluxo Lex (chat) | `ws_channel_id` NOT NULL → coorte `lex` |
| Fluxo Self Sale | `ws_channel_id` NULL → coorte `self_sale`; pré-form em `clientes_contatos` |
| Base KPI | `clientes` ∪ contatos exclusivos (email não duplicado) |
| Dedup | `email_norm`, último registro; `lead_key` = `cliente:id` / `contato:id` |
| Match proposta | CPF → cep#numero → email (JSON) |
| Match venda | CPF → `public.clientes.codigoproposta` → cep+numero |
| Tempo lead → venda | `clientes.created_at` → `propostas.datavenda` (confirmar vs `vendas.created_at`) |

### Vendas e propostas (ambos funis)

| Tema | Regra |
|------|--------|
| Vendedor | `users.codigo = propostas.codigovendedor = vendas.codigovendedor` |
| Proposta ↔ venda | `propostas.codigoproposta = vendas.codigoproposta` |
| Proposta converteu | `propostas.venda = true` |
| Contagem de vendas | Excluir cancelado (`NOT ILIKE '%CANCEL%'` no dash cliente) |
| Venda “faturando” | `LIBERADA` / `LIBERADO` |
| Cliente assinado CRM | `public.clientes` (≠ `leads.clientes`) |

### Dashboard KPIs Lex (Node-RED)

- Definições: [Context/kpis-lex-dashboard.md](Context/kpis-lex-dashboard.md)
- **Legado a migrar:** `email_key` → `lead_dedup_key`; funil `ASC` → `DESC`; `teve_lex` → `lex_interagiu`; escopar chat via `consultores_lex`

---

## Onde achar cada coisa

### Context/ — o que é cada tabela e fluxo

| Arquivo | Conteúdo |
|---------|----------|
| [tipos-de-leads.md](Context/tipos-de-leads.md) | Mapa do schema `leads` |
| [regras-agente.md](Context/regras-agente.md) | **Obrigatório:** desambiguar “lead” |
| [lex-vs-clientes.md](Context/lex-vs-clientes.md) | **Lead Lex vs Lead Cliente** |
| [consultores_lex.md](Context/consultores_lex.md) | Colunas, LP, deeplink, Branch, UTMs, funil Lex |
| [chat_messages.md](Context/chat_messages.md) | Chat Lex + Cliente, atendimento, sistema, online |
| [kpis-lex-dashboard.md](Context/kpis-lex-dashboard.md) | KPIs período A/B/dia, atendimento, vendas de leads |
| [public.users.md](Context/public.users.md) | APP vendedores, `codigo`, gestor, cadastro |
| [propostas.md](Context/propostas.md) | Propostas por Lex, flag `venda` |
| [vendas.md](Context/vendas.md) | Vendas, status LIBERADA / cancelada |
| [desempenho-lex-pos-cadastro.md](Context/desempenho-lex-pos-cadastro.md) | Funil lead → venda |
| [queries-canonicas-lex.md](Context/queries-canonicas-lex.md) | Tempos e SQL padrão (Q1–Q8) |
| [fluxo-lp-clientes.md](Context/fluxo-lp-clientes.md) | LP cliente: Lex vs Self Sale |
| [clientes.md](Context/clientes.md) | `leads.clientes` |
| [clientes_contatos.md](Context/clientes_contatos.md) | Pré-form self sale |
| [public.clientes.md](Context/public.clientes.md) | CRM clientes assinados |
| [kpis-clientes-dashboard.md](Context/kpis-clientes-dashboard.md) | KPIs Node-RED cliente |
| [desempenho-lead-cliente.md](Context/desempenho-lead-cliente.md) | Funil cliente → venda |
| [queries-canonicas-clientes.md](Context/queries-canonicas-clientes.md) | Tempos lead cliente |
| [_template-tabela.md](Context/_template-tabela.md) | Modelo para novas tabelas |
| [README.md](Context/README.md) | Índice da pasta |

### SQL/ — regras e exemplos para o agente

| Arquivo | Conteúdo |
|---------|----------|
| [regra-lex-lead-dedup-key.sql](SQL/regra-lex-lead-dedup-key.sql) | Chave `lead_dedup_key` |
| [regra-lex-deduplicacao.sql](SQL/regra-lex-deduplicacao.sql) | DISTINCT ON, último registro |
| [regra-lex-join-users.sql](SQL/regra-lex-join-users.sql) | Join LATERAL → `public.users` |
| [regra-lex-cadastro-app.sql](SQL/regra-lex-cadastro-app.sql) | Cadastro = `users` |
| [regra-lex-email-key.sql](SQL/regra-lex-email-key.sql) | Legado (só e-mail) |
| [dash-kpis-lex-consultores.sql](SQL/dash-kpis-lex-consultores.sql) | Índice KPIs + checklist migração |
| [regra-chat-escopo.sql](SQL/regra-chat-escopo.sql) | Join obrigatório Lex/Clientes |
| [regra-chat-atendimento.sql](SQL/regra-chat-atendimento.sql) | lead_falou, lex_interagiu |
| [regra-user-vendas-propostas.sql](SQL/regra-user-vendas-propostas.sql) | users → propostas → vendas |
| [queries-canonicas-lex.sql](SQL/queries-canonicas-lex.sql) | Tempos lead/cadastro/proposta/venda |
| [regra-cliente-lead-unificacao.sql](SQL/regra-cliente-lead-unificacao.sql) | clientes + contatos exclusivos |
| [regra-cliente-match-proposta-venda.sql](SQL/regra-cliente-match-proposta-venda.sql) | Match CPF/cep/email |
| [dash-kpis-clientes.sql](SQL/dash-kpis-clientes.sql) | Índice KPIs cliente |
| [queries-canonicas-clientes.sql](SQL/queries-canonicas-clientes.sql) | Tempo lead → venda |
| [_template-regra.sql](SQL/_template-regra.sql) | Modelo para novas regras |
| [README.md](SQL/README.md) | Índice da pasta |

---

## Por pergunta de negócio → onde olhar

| Pergunta | Onde |
|----------|------|
| Quantos leads Lex únicos no período? | `lead_dedup_key` + [kpis-lex-dashboard](Context/kpis-lex-dashboard.md) |
| Lead virou Lex cadastrado? | [regra-lex-join-users](SQL/regra-lex-join-users.sql) |
| Baixou app / entrou na loja? | [consultores_lex](Context/consultores_lex.md) — flags + user |
| Lead foi atendido no chat? | [chat_messages](Context/chat_messages.md) — `lex_interagiu` |
| Lead falou no chat? | [regra-chat-atendimento](SQL/regra-chat-atendimento.sql) |
| UTMs do lead Lex? | [consultores_lex](Context/consultores_lex.md) |
| Vendas originadas de lead Lex? | [kpis-lex-dashboard](Context/kpis-lex-dashboard.md) — `vendasDeLeads` |
| Lex gerou propostas / vendas? | [desempenho-lex-pos-cadastro](Context/desempenho-lex-pos-cadastro.md) |
| Tempo lead → cadastro / proposta / venda? | [queries-canonicas-lex](Context/queries-canonicas-lex.md) — Q7 |
| Vendas liberadas (faturando)? | [vendas](Context/vendas.md) — `status = 'LIBERADA'` |
| Código do Lex | [public.users](Context/public.users.md) — `codigo` |
| Chat misturando Lex e Cliente? | [regra-chat-escopo](SQL/regra-chat-escopo.sql) |
| Leads cliente self sale vs lex? | [fluxo-lp-clientes](Context/fluxo-lp-clientes.md) — `ws_channel_id` |
| Lead cliente gerou proposta/venda? | [kpis-clientes-dashboard](Context/kpis-clientes-dashboard.md) |
| Tempo lead cliente → venda? | [queries-canonicas-clientes](Context/queries-canonicas-clientes.md) |
| Venda do cliente: vendedor foi Lead Lex? | `vendas.codigovendedor` → `users` → `consultores_lex` |
| `leads.clientes` vs `public.clientes`? | [lex-vs-clientes](Context/lex-vs-clientes.md), [public.clientes](Context/public.clientes.md) |

---

## Próximos passos (pendências)

- [ ] **Cursor rules** (após validar docs Lex + Cliente)
- [ ] Atualizar Node-RED Lex e Cliente (`lex_interagiu`, `lead_dedup_key`)
- [ ] Confirmar âncora tempo venda: `datavenda` vs `vendas.created_at`
- [ ] Schema completo `public.clientes` no banco (doc usou colunas do KPI)
- [ ] Escopar `chat_messages` RT só canais de `leads.clientes` / `consultores_lex`

---

## Como contribuir

1. Novo contexto de tabela → `Context/<tabela>.md` (copiar `_template-tabela.md`)
2. Nova regra SQL → `SQL/regra-<tema>.sql`
3. Atualizar este **SUMARIO.md** e os READMEs das pastas
