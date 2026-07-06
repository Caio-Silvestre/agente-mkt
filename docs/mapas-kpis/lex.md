# Mapa de KPIs — Lead Lex

Referência rápida: nome JSON → definição → arquivos.

**Match detalhado:** [Context/lex/match-kpis-lex.txt](../../Context/lex/match-kpis-lex.txt)  
**Definição completa:** [Context/lex/kpis-lex-dashboard.md](../../Context/lex/kpis-lex-dashboard.md)  
**Auditoria individual:** [SQL/auditoria/lex/](../../SQL/auditoria/lex/)

---

## Parâmetros

| Parâmetro | Uso |
|-----------|-----|
| `startDate` / `endDate` | Período A |
| `startDate2` / `endDate2` | Período B |
| `compareEnabled` | `false` ignora B |
| `numerosDia` | `CURRENT_DATE` (automático) |
| `HISTORICO_INICIO` | `'2025-09-01'` — pool `vendasDeLeads` |

---

## KPIs por período (`periodoA` / `periodoB` / `numerosDia`)

| KPI JSON | Definição | Tabelas / match | SQL auditoria |
|----------|-----------|-----------------|---------------|
| `totalLeads` | Contagem bruta no período (sem dedup) | `consultores_lex.created_at` | [kpi-total-leads.sql](../../SQL/auditoria/lex/kpi-total-leads.sql) |
| `leadsUnicos` | 1 por `lead_dedup_key`, último DESC | `COALESCE(email, branchio_code)` | [kpi-leads-unicos.sql](../../SQL/auditoria/lex/kpi-leads-unicos.sql) |
| `baixaramApp` | `download_app` OU `user_id` NOT NULL | → `public.users` | [kpi-baixaram-app.sql](../../SQL/auditoria/lex/kpi-baixaram-app.sql) |
| `cadastroRealizado` | `user_id` NOT NULL | email \| branchio; `datacadastro` no período | [kpi-cadastro-realizado.sql](../../SQL/auditoria/lex/kpi-cadastro-realizado.sql) |
| `lexAtribuidosGestor` | Cadastrado + `superior_imediato <> 'Lex00000'` | `users.superior_imediato` | [kpi-lex-atribuidos-gestor.sql](../../SQL/auditoria/lex/kpi-lex-atribuidos-gestor.sql) |
| `lexVendendo` | Lead do período cadastrado com venda após lead | `users.codigo` = `vendas.codigovendedor`; `datavenda >= lead` | [kpi-lex-vendendo.sql](../../SQL/auditoria/lex/kpi-lex-vendendo.sql) |
| `vendasDeLeads` | Vendas do período atribuíveis a leads MKT | Pool desde 2025-09-01; `COUNT(DISTINCT codigoproposta)` | [kpi-vendas-de-leads.sql](../../SQL/auditoria/lex/kpi-vendas-de-leads.sql) |

---

## Atendimento — tempo real (sem filtro de data)

| KPI JSON | Definição | SQL auditoria |
|----------|-----------|---------------|
| `semAtendimento` | Canal online, lead no chat, consultor **não** interagiu | [kpi-atendimento-rt.sql](../../SQL/auditoria/lex/kpi-atendimento-rt.sql) |
| `emAtendimento` | Canal online + `lex_interagiu` | idem |

Escopo: canais de `consultores_lex.ws_channel_id` apenas.

---

## Atendimento — período A (`atendimento` no JSON)

| KPI JSON | Definição | SQL auditoria |
|----------|-----------|---------------|
| `atendido` | `only_code = false` AND `lex_interagiu` | [kpi-atendimento-periodo.sql](../../SQL/auditoria/lex/kpi-atendimento-periodo.sql) |
| `semAtendimentoPeriodo` | `only_code = false` AND NOT `lex_interagiu` | idem |
| `onlyCode` | `only_code = true` AND NOT `lead_falou` | idem |
| `atendidoCadastrou` | `atendido` + `cadastrou` (Variante A) | idem |
| `onlyCodeCadastrou` | `onlyCode` + `cadastrou` | idem |

---

## Implementação

| Camada | Arquivo |
|--------|---------|
| Node-RED | `NodeRED/lex/experimental/kpi-lead-lex.js` ⚠️ |
| DBeaver JSON | `SQL/lex/dash-kpis-lex-dbeaver.sql` |
| DBeaver resumo | `SQL/lex/dash-kpis-lex-dbeaver-resumo.sql` |
| Comparativo legado | `SQL/auditoria/lex/dash-kpis-lex-dbeaver-auditoria.sql` |

---

## Chaves e âncoras

| Conceito | Expressão |
|----------|-----------|
| `lead_dedup_key` | `COALESCE(lower(trim(email)), trim(branchio_code))` |
| Cadastro | `public.users` via email ou `branchio_code` |
| Venda | `propostas.datavenda` (JOIN `vendas.codigoproposta`) |
| Cancelada | `status ILIKE '%CANCEL%'` |
| Liberada | `status IN ('LIBERADA', 'LIBERADO')` |
| `lex_interagiu` | `id_lex` + conteúdo/anexo fora das 4 msgs sistema |
