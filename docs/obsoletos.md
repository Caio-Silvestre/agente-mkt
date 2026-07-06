# Arquivos obsoletos e experimental

Registro de artefatos que **não** devem ser usados em produção sem revisão.

---

## Experimental (não deployar no CRM)

| Arquivo | Status | Substituto / nota |
|---------|--------|-------------------|
| [NodeRED/lex/experimental/kpi-lead-lex.js](../NodeRED/lex/experimental/kpi-lead-lex.js) | **Experimental v2** | Dashboard Lex em produção ainda pode usar script legado no CRM. Validar com `SQL/lex/dash-kpis-lex-dbeaver-resumo.sql` antes de deploy. |

---

## Legado / deprecated

| Arquivo | Motivo | Usar em vez de |
|---------|--------|----------------|
| [SQL/lex/_obsoleto/regra-lex-email-key.sql](../SQL/lex/_obsoleto/regra-lex-email-key.sql) | Dedup só por e-mail (Node-RED legado) | [SQL/lex/regra-lex-lead-dedup-key.sql](../SQL/lex/regra-lex-lead-dedup-key.sql) |
| `email_key` em queries antigas | Primeiro registro ASC | `lead_dedup_key` + último registro DESC |

---

## Índices (não são queries executáveis)

Estes arquivos **apontam** para os SQL/DBeaver corretos — não rodar como query única:

| Arquivo | Função |
|---------|--------|
| [SQL/lex/dash-kpis-lex-consultores.sql](../SQL/lex/dash-kpis-lex-consultores.sql) | Índice KPIs Lex |
| [SQL/cliente/dash-kpis-clientes.sql](../SQL/cliente/dash-kpis-clientes.sql) | Índice KPIs Cliente |

---

## Definições legadas (migração v2)

| Legado | v2 atual | Doc |
|--------|----------|-----|
| `teve_lex` (`id_lex IS NOT NULL`) | `lex_interagiu` | [chat_messages](../Context/compartilhado/chat_messages.md) |
| `vendas.created_at` no período | `propostas.datavenda` | [kpis-clientes-dashboard](../Context/cliente/kpis-clientes-dashboard.md) |
| Dedup e-mail ASC (Lex) | `COALESCE(email, branchio)` DESC | [auditoria-mudancas-v2](../Context/compartilhado/auditoria-mudancas-v2.md) |
| Match lista CEP→CPF→email | CPF→CEP→email | [match-kpis-clientes](../Context/cliente/match-kpis-clientes.txt) |

---

## Arquivos ignorados pelo domínio

| Coluna / flag | Motivo |
|---------------|--------|
| `consultores_lex.onboarding_etapa_envio` | Descontinuada |
| `leads.clientes.progress` | Régua antiga — ignorar |
| `register_app` como cadastro Lex | Cadastro oficial = `public.users` |
