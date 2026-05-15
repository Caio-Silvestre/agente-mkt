# KPIs Lex — dashboard (Node-RED)

Fonte: script Node-RED **VARIANTE A**. **Regras alvo** abaixo; o flow em produção ainda pode usar trechos legados (só `email_key`, dedup ASC no funil) até atualizar.

SQL: `SQL/dash-kpis-lex-consultores.sql`, `SQL/regra-lex-lead-dedup-key.sql`, `SQL/regra-lex-deduplicacao.sql`

## Parâmetros

| Parâmetro | Uso |
|-----------|-----|
| `startDate` / `endDate` | Período A |
| `startDate2` / `endDate2` | Período B |
| `numerosDia` | `CURRENT_DATE` |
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

## Deduplicação (regra alvo)

| Onde | Ordenação | Registro |
|------|-----------|----------|
| Funil (`base_*`, `leads_pool_*`) | `created_at DESC`, `id DESC` | **Último** do período |
| Chat por período (`leads_periodo_*_chats`) | idem | **Último** (alinha com estado do canal) |

- **Ordem no pipeline:** dedup do lead → depois join `public.users` (não priorizar user na dedup).
- **Legado Node-RED:** funil usava `ASC` (primeiro); migrar para `DESC`.

## Casamento lead → `public.users`

Apenas **e-mail** ou **branchio_code** (sem `cpfcnpj`).

```sql
(lower(u.email) = lower(cl.email))
OR (cl.branchio_code = u.branchio_code)
```

- Cadastro oficial: `user_id IS NOT NULL`.
- Filtro de período em `u.datacadastro` quando aplicável.
- `register_app` não usado.

## KPIs por período (A / B / dia)

| KPI | Definição |
|-----|-----------|
| `totalLeads` | `COUNT(*)` sem dedup |
| `leadsUnicos` | Base deduplicada por `lead_dedup_key` (último registro) |
| `baixaramApp` | `download_app` **OU** `user_id IS NOT NULL` |
| `cadastroRealizado` | `user_id IS NOT NULL` |
| `lexAtribuidosGestor` | Cadastrado e `superior_imediato <> 'Lex00000'` |
| `lexVendendo` | Venda em `vendas` após `lead_created_at`, status não cancelado — ver [vendas.md](./vendas.md) |
| `vendasDeLeads` | `COUNT(DISTINCT codigoproposta)` no período, pool histórico desde `2025-09-01` |

Para **vendas liberadas** (faturando): `status = 'LIBERADA'` — ver [vendas.md](./vendas.md). Não está no Node-RED legado; usar em análises Growth.

## Atendimento (`leads.chat_messages`)

**Escopo:** sempre partir de `leads.consultores_lex` (Lex). Ver [chat_messages.md](./chat_messages.md).

### Status online (tempo real)

Última msg do canal define `is_online`:

```sql
(ARRAY_AGG(cm.is_online ORDER BY cm.created_at DESC, cm.id DESC))[1] AS is_online_atual
```

### Mensagens de sistema (excluir de conversa)

```text
Lead entrou no chat | Lead saiu no chat
Consultor entrou no chat | Consultor saiu no chat
```

**`lead_falou` (alvo):** `token_cliente IS NOT NULL` e `content` fora da lista acima.

**`lex_interagiu` / atendido real (alvo):** `id_lex IS NOT NULL` e conteúdo/anexo **fora** dos quatro eventos — **não** basta “Consultor entrou no chat”.

**Legado Node-RED:** `teve_lex := id_lex IS NOT NULL` — superestima atendimento; migrar para `lex_interagiu`.

### Métricas de atendimento (período A)

Base: último lead (`lead_dedup_key`) com `ws_channel_id`. Join `cm.channel_id = cl.ws_channel_id`.

| KPI | Lógica resumida |
|-----|-----------------|
| `semAtendimento` / `emAtendimento` | RT: `tem_cliente`, Lex no canal, `is_online_atual` |
| `atendido` | `only_code = false` e **`lex_interagiu`** (não só consultor entrou) |
| `semAtendimentoPeriodo` | `only_code = false` e sem interação Lex real |
| `onlyCode` | `only_code = true` e não `lead_falou` |
| `atendidoCadastrou` / `onlyCodeCadastrou` | + `cadastrou` em `users` |

## Tabelas auxiliares

| Tabela | Uso |
|--------|-----|
| `leads.chat_messages` | Atendimento, online, `lead_falou` |
| `public.users` | Cadastro, `codigo`, gestor |
| `vendas` | `lexVendendo`, `vendasDeLeads` |

## Migração do Node-RED (checklist)

1. Trocar `email_key` por `lead_dedup_key` em todas as CTEs.
2. `ORDER BY lead_dedup_key, cl.created_at DESC, cl.id DESC` em `base_*` e `leads_pool_*`.
3. Incluir leads sem e-mail com `branchio_code` em `leadsUnicos`.
4. Manter join users só com e-mail + `branchio_code` **após** dedup.
5. Escopar `chat_messages` via `consultores_lex`; trocar `teve_lex` por `lex_interagiu`.
