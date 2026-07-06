# leads.chat_messages

## Propósito

Mensagens e eventos de **chat em tempo real** (WebSocket). Usada em **dois funis**:

| Funil | Tabela de partida | Ligação |
|-------|-------------------|---------|
| **Lex** (virar vendedor) | `leads.consultores_lex` | `cl.ws_channel_id = cm.channel_id` |
| **Cliente** (energia solar) | `leads.clientes` | `c.ws_channel_id = cm.channel_id` — **não** usar `clientes_contatos` (fluxo sem chat) |

**Regra obrigatória:** nunca consultar `chat_messages` “solta” no escopo de um funil. Sem partir de `consultores_lex` ou `clientes`, os canais **se misturam**.

## Colunas

| Coluna | Tipo | Descrição |
|--------|------|-----------|
| `id` | serial4 | PK |
| `channel_id` | text | = `ws_channel_id` do lead (Lex ou Cliente) |
| `token_cliente` | text | = `cliente_token` do lead; **preenchido → mensagem/evento do lado do lead** |
| `id_lex` | int4 | `public.users.id` do Lex na conversa; **preenchido → mensagem/evento do lado do consultor** |
| `content` | text | Texto da mensagem ou evento de sistema |
| `attachment_url` | text | URL do anexo |
| `attachment_type` | varchar(32) | `image`, `video`, `audio`, `document` |
| `created_at` | timestamp | Criação (`default now()`) |
| `updated_at` | timestamp | Atualização |
| `is_online` | bool | **Principal nas dashboards** — última msg do canal reflete estado |
| `consultor_online` | bool | Válida; em linhas só do lead (`token_cliente`, sem `id_lex`) costuma ser **NULL** |

## Semântica das colunas de autor

| Padrão na linha | Significado |
|-----------------|-------------|
| `token_cliente` preenchido, `id_lex` NULL | Lado **lead** (ex.: “Lead entrou no chat”) |
| `id_lex` preenchido, `token_cliente` NULL | Lado **consultor** (ex.: “Consultor entrou no chat”) |
| Conversa **sem** `id_lex` em mensagens reais | Lex **nunca falou** — lead sozinho aguardando atendimento |
| `Consultor entrou no chat` | **Não** conta como atendimento — só presença/sistema |

## Mensagens de sistema (entrada / saída)

Excluir de “lead falou”, “Lex atendeu” e métricas de conteúdo:

```text
Lead entrou no chat
Lead saiu do chat
Consultor entrou no chat
Consultor saiu no chat
```

No print de exemplo: várias linhas “Lead entrou” com `token_cliente`; “Consultor entrou” com `id_lex` — eventos repetidos a cada entrada.

## Regras de consulta

### 1. Escopo por funil (Lex)

```sql
FROM leads.consultores_lex cl
INNER JOIN leads.chat_messages cm
  ON cm.channel_id = cl.ws_channel_id
WHERE cl.ws_channel_id IS NOT NULL
```

### 2. Status online (tempo real)

Última mensagem do canal define o estado:

```sql
(ARRAY_AGG(cm.is_online ORDER BY cm.created_at DESC, cm.id DESC))[1] AS is_online_atual
```

Usar o lead **mais recente** em `consultores_lex` (mesmo `channel_id` pode reabrir no tempo).

### 3. Lead falou

```sql
cm.token_cliente IS NOT NULL
AND cm.content IS NOT NULL
AND cm.content NOT IN (
  'Lead entrou no chat',
  'Lead saiu do chat',
  'Consultor entrou no chat',
  'Consultor saiu no chat'
)
```

**Anexo sem texto conta** como interação (`attachment_url IS NOT NULL`).

### 4. Lex interagiu (atendimento real)

**Não** usar só `id_lex IS NOT NULL` — “Consultor entrou” tem `id_lex` e **não** é atendimento.

```sql
cm.id_lex IS NOT NULL
AND (
  (cm.content IS NOT NULL AND cm.content NOT IN (... sistema ...))
  OR cm.attachment_url IS NOT NULL
)
```

### 5. Lead aguardando (sem Lex na conversa)

Canal com lead presente, mas **nenhuma** mensagem Lex fora eventos de sistema — ou só eventos “Consultor entrou/saiu” sem conteúdo de atendimento.

Alinhar com KPI `semAtendimento` / `teve_lex` em [kpis-lex-dashboard.md](../lex/kpis-lex-dashboard.md).

### 6. Agregação por canal (RT)

```sql
SELECT
  cm.channel_id,
  BOOL_OR(cm.token_cliente IS NOT NULL) AS tem_cliente,
  BOOL_OR(
    cm.id_lex IS NOT NULL
    AND cm.content NOT IN (... sistema ...)
  ) AS tem_lex_real,
  (ARRAY_AGG(cm.is_online ORDER BY cm.created_at DESC, cm.id DESC))[1] AS is_online_atual
FROM leads.chat_messages cm
INNER JOIN leads.consultores_lex cl ON cl.ws_channel_id = cm.channel_id
-- filtro período / dedup do lead conforme regras Lex
GROUP BY cm.channel_id
```

## Relacionamentos

| Tabela | Campo |
|--------|-------|
| `leads.consultores_lex` | `ws_channel_id`, `cliente_token` |
| `leads.clientes` | `ws_channel_id` — ver doc `clientes` *(em construção)* |
| `public.users` | `id` = `id_lex` |

## SQL relacionado

| Arquivo | Conteúdo |
|---------|----------|
| `SQL/regra-chat-escopo.sql` | Join obrigatório Lex/Cliente |
| `SQL/regra-chat-atendimento.sql` | `lead_falou`, `lex_interagiu`, sistema |

## Apontamento — Node-RED legado

O script de KPIs Lex usava `teve_lex := EXISTS (id_lex IS NOT NULL)`, o que **marca atendido** só com “Consultor entrou no chat”. Ajustar para **lex_interagiu** (regra 4) ao migrar o flow.

## Decisões registradas

| # | Resposta |
|---|----------|
| 01 | Funil cliente: join direto em `leads.clientes`; `clientes_contatos` é outro fluxo **sem chat** |
| 02 | Anexo sem `content` **conta** como lead falou / Lex atendeu |
| 03 | Dashboard usa **`is_online`**; `consultor_online` é válida mas NULL em linhas só `token_cliente` |
