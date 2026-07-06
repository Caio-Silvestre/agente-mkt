# KPIs Lex — dashboard (Node-RED v2)

Script: `NodeRED/lex/experimental/kpi-lead-lex.js` ⚠️ experimental  
Match: `Context/lex/match-kpis-lex.txt`  
SQL DBeaver: `SQL/lex/dash-kpis-lex-dbeaver.sql`, `SQL/lex/dash-kpis-lex-dbeaver-resumo.sql`  
SQL regras: `SQL/lex/dash-kpis-lex-consultores.sql`, `SQL/lex/regra-lex-lead-dedup-key.sql`, `SQL/lex/regra-lex-deduplicacao.sql`

## Parâmetros

| Parâmetro | Uso |
|-----------|-----|
| `startDate` / `endDate` | Período A (obrigatórios) |
| `startDate2` / `endDate2` | Período B |
| `compareEnabled` | `false` ignora período B |
| `numerosDia` | `CURRENT_DATE` (automático) |
| `HISTORICO_INICIO` | `'2025-09-01'` — pool **vendasDeLeads** |

## Chave de deduplicação (`lead_dedup_key`)

```sql
COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) AS lead_dedup_key
```

- **Com e-mail:** dedup por e-mail normalizado.
- **Sem e-mail (deeplink):** dedup por `branchio_code` — entram em **leadsUnicos**.
- Exige `lead_dedup_key IS NOT NULL` na base deduplicada.

## Deduplicação

| Onde | Ordenação | Registro |
|------|-----------|----------|
| Funil (`base_*`, `leads_pool_*`) | `created_at DESC`, `id DESC` | **Último** do período |
| Chat por período (`leads_periodo_a_chats`) | idem | **Último** |

Dedup do lead **antes** do join `public.users`.

## Casamento lead → `public.users`

Apenas **e-mail** ou **branchio_code** (sem `cpfcnpj`).

```sql
(lower(u.email) = lower(cl.email))
OR (cl.branchio_code = u.branchio_code)
```

- Cadastro oficial: `user_id IS NOT NULL`.
- Filtro de período em `u.datacadastro` quando aplicável (Variante A no `cadastrou` do chat).

## KPIs por período (A / B / dia)

| KPI | Definição |
|-----|-----------|
| `totalLeads` | `COUNT(*)` sem dedup |
| `leadsUnicos` | Base deduplicada por `lead_dedup_key` (último registro) |
| `baixaramApp` | `download_app` **OU** `user_id IS NOT NULL` |
| `cadastroRealizado` | `user_id IS NOT NULL` |
| `lexAtribuidosGestor` | Cadastrado e `superior_imediato <> 'Lex00000'` |
| `lexVendendo` | Lead do período cadastrado com venda (`datavenda >= lead`) não cancelada — sem filtro de mês na venda |
| `vendasDeLeads` | `COUNT(DISTINCT codigoproposta)` com `datavenda` no período, pool histórico desde `2025-09-01` |

**Âncora de venda:** `propostas.datavenda` via JOIN em `vendas.codigoproposta` (alinhado a KPI Cliente v2).

## Atendimento (`leads.chat_messages`)

**Escopo:** canais de `leads.consultores_lex.ws_channel_id` apenas. Ver [chat_messages.md](../compartilhado/chat_messages.md).

### Mensagens de sistema (excluir)

```text
Lead entrou no chat | Lead saiu do chat
Consultor entrou no chat | Consultor saiu no chat
```

**`lead_falou`:** `token_cliente` + `content` fora da lista acima.

**`lex_interagiu`:** `id_lex` + conteúdo/anexo fora dos quatro eventos.

### Métricas de atendimento (período A no JSON)

| KPI | Lógica |
|-----|--------|
| `semAtendimento` / `emAtendimento` | RT — escopo Lex, `is_online_atual` |
| `atendido` | `only_code = false` e `lex_interagiu` |
| `semAtendimentoPeriodo` | `only_code = false` e sem `lex_interagiu` |
| `onlyCode` | `only_code = true` e não `lead_falou` |
| `atendidoCadastrou` / `onlyCodeCadastrou` | + `cadastrou` em `users` (Variante A) |

## Migração vs legado

| Legado | v2 |
|--------|-----|
| `email_key` só e-mail | `lead_dedup_key` (e-mail \| branchio) |
| Dedup `ASC` no funil | `DESC` (último registro) |
| `teve_lex` (`id_lex IS NOT NULL`) | `lex_interagiu` |
| Chat global | Escopo `consultores_lex` |
| `vendas.created_at` | `propostas.datavenda` |

## Apontamentos

1. `vendasDeLeads` usa **pool histórico** — vendas do mês podem vir de leads captados antes do período.
2. `lexVendendo` conta leads **do período** que já venderam (qualquer mês, com `datavenda >= lead`).
3. Vendas sem `datavenda` em `propostas` não entram nas métricas de venda.

## Auditoria (números divergentes)

Se KPIs ~dobraram após v2: [auditoria-mudancas-v2.md](../compartilhado/auditoria-mudancas-v2.md)  
SQL: `SQL/auditoria/lex/dash-kpis-lex-dbeaver-auditoria.sql`
