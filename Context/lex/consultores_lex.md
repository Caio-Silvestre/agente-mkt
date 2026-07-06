# leads.consultores_lex

## Propósito

Tabela de **leads captados com interesse em se tornar Lex** (vendedor/consultor via APP).

Funil: LPs, formulários, deeplink **Branch.io**, chat de onboarding e cadastro no APP → `public.users`.

## Negócio (resumo)

- Empresa vende **energia solar**.
- **Lex** = vendedor cadastrado no APP.
- Relação esperada: **1 lead → no máximo 1 usuário** em `public.users`.

## Origem e alimentação

| Origem | O que grava | Observação |
|--------|-------------|------------|
| **Landing pages (LP)** | Formulário parcial ou completo | Campos variam por LP |
| **APP / deeplink Branch** | Flags, `branchio_*`, UTMs | Pode faltar nome, e-mail, etc. |
| **Mesma linha ao longo do funil** | Insert na LP + **update** no deeplink | Ligados por `branchio_code` |

## Ciclo de vida do registro

1. Lead pode nascer no **envio da LP** ou no **clique deeplink**.
2. Evolução na **mesma linha** (update), tipicamente via `branchio_code`.
3. Cadastro confirmado só por **`public.users`** — não confiar em `register_app`.

## Colunas

| Coluna | Tipo | Descrição |
|--------|------|-----------|
| `id` | serial4 | PK |
| `full_name` | varchar(150) | Nome (pode faltar no deeplink) |
| `phone` | varchar(20) | Telefone |
| `email` | varchar(150) | E-mail — chave de dedup nos KPIs atuais |
| `cep`, `address`, `number`, `state`, `city` | — | Endereço |
| `onboarding_etapa_envio` | numeric(3,1) | **Descontinuada — ignorar** |
| `created_at` | timestamp | Criação (`default now()`) |
| `cliente_token` | varchar(255) | Token WS; **não usar** para métricas de chat (erros na LP) |
| `ws_channel_id` | varchar(255) | Canal do chat — **usar** para atendimento |
| `ws_token` | text | Token WebSocket |
| `geo_ref`, `latitude`, `longitude` | — | Geolocalização |
| `only_code` | bool | Fluxo “só quero o código” (LP específica) |
| `enter_app_store` | bool | Clicou deeplink na LP |
| `download_app` | bool | App baixado via deeplink |
| `register_app` | bool | **Não usar em KPI** — usar `public.users` |
| `branchio_code` | varchar(255) | UUID do link; também em `users.branchio_code` |
| `branchio_data` | jsonb | Payload Branch.io |
| `utm_*` | varchar(200) | Atribuição MKT (app ou URL da LP) |

## Fluxo LP Lex — chat vs only_code

Em uma LP de captação Lex havia dois caminhos:

| Fluxo | `only_code` | Comportamento |
|-------|-------------|---------------|
| **Comum** | `false` | Gera `ws_channel_id`; lead conversa com Lex no chat para ser instruído e obter código de indicação |
| **Só código** | `true` | Ao Lex entrar no chat, mensagem automática: *"O lead só quis o codigo, enviamos seu codigo para ele"* — envia `public.users.codigo` do Lex atendente |

- Outras LPs alimentam a tabela **sem** opção `only_code`.
- KPIs de atendimento tratam `only_code` separadamente — ver [kpis-lex-dashboard.md](./kpis-lex-dashboard.md).

## Funil (flags)

| Campo | Significado |
|-------|-------------|
| `enter_app_store` | Post na LP ao clicar no deeplink |
| `download_app` | `true` se deeplink veio do app |
| `register_app` | Objetivo legado; **métrica oficial = row em `users`** |

**Baixou app (dashboard):** `download_app = true` **OU** usuário encontrado em `public.users`.

## Casamento com `public.users`

| Regra | Detalhe |
|-------|---------|
| Cardinalidade | 1 lead : 1 user |
| Match | `lower(email)` **OU** `branchio_code` (somente estes dois) |
| Cadastro oficial | `user_id IS NOT NULL` após join |
| Se existe user | Existe `branchio_code` no user |

Join com filtro de **`u.datacadastro`** no período analisado (ver `SQL/regra-lex-join-users.sql`).

## Deduplicação

Chave `lead_dedup_key`:

```sql
COALESCE(
  NULLIF(lower(trim(email)), ''),
  NULLIF(trim(branchio_code), '')
)
```

| Regra | Detalhe |
|-------|---------|
| Registro vencedor | **Último** no período (`created_at DESC`, `id DESC`) — funil e chat |
| Sem e-mail | Conta em **leadsUnicos** via `branchio_code` |
| Ordem no pipeline | Dedup do lead **antes** do join com `users` (sem priorizar user na dedup) |

Ver [kpis-lex-dashboard.md](./kpis-lex-dashboard.md).

## UTMs

Salvos sobretudo no APP; possível captura na URL da LP. Ver colunas `utm_source` … `utm_term`.

## Relacionamentos

| Entidade | Ligação |
|----------|---------|
| `public.users` | [public.users.md](../compartilhado/public.users.md) — `email`, `branchio_code`, `codigo` |
| `public.propostas` | `users.codigo = propostas.codigovendedor` |
| `public.vendas` | `users.codigo = vendas.codigovendedor` — [vendas.md](../compartilhado/vendas.md) |
| `leads.chat_messages` | `channel_id` = `ws_channel_id` — [chat_messages.md](../compartilhado/chat_messages.md) |
| `vendas` | `codigovendedor` = `users.codigo` |

## SQL relacionado

| Arquivo | Conteúdo |
|---------|----------|
| `SQL/lex/regra-lex-lead-dedup-key.sql` | Chave `lead_dedup_key` (e-mail ou branchio) |
| `SQL/lex/_obsoleto/regra-lex-email-key.sql` | **Legado** (só e-mail) |
| `SQL/lex/regra-lex-deduplicacao.sql` | DISTINCT ON (ASC vs DESC) |
| `SQL/lex/regra-lex-join-users.sql` | LATERAL join users |
| `SQL/lex/dash-kpis-lex-consultores.sql` | Índice do dashboard |
| `SQL/lex/regra-lex-cadastro-app.sql` | Redireciona para join-users |

## Notas do analista

1. **`register_app`:** ignorar; cadastro = `public.users`.
2. **`cliente_token`:** não usar; **`ws_channel_id`** para chat.
3. **Chat online:** última linha em `chat_messages` define `is_online` — alinha dedup do lead ao registro mais recente.
4. **Node-RED:** atualizar flow para `lead_dedup_key` + `DESC` no funil (hoje parte do script ainda é legado).
5. **`onboarding_etapa_envio`:** descontinuada.

## Perguntas resolvidas

| # | Resposta |
|---|----------|
| 01 | 1:1 lead/user; match só email e branchio_code |
| 02 | Insert + update na mesma linha via `branchio_code` |
| 03 | Dedup por `lead_dedup_key`; último registro; depois join users |
| 04 | `only_code` = fluxo só código na LP Lex |
| 05 | `onboarding_etapa_envio` ignorar |
| 06 | `cliente_token` não confiável; `ws_channel_id` sim |
| 07 | Cadastro oficial = existência em `users` |
