# leads.clientes

## Propósito

**Lead Cliente** — pessoa interessada em **energia solar** como consumidor final.

- Fluxo **Lex** (chat): form completo + `ws_channel_id`.
- Fluxo **Self Sale**: form principal após `clientes_contatos`.

Ver [fluxo-lp-clientes.md](./fluxo-lp-clientes.md).

## Coortes (dashboard)

```sql
CASE WHEN ws_channel_id IS NULL THEN 'self_sale' ELSE 'lex' END AS cohorte
```

| Coorte | Significado |
|--------|-------------|
| `lex` | Quis falar com vendedor (`ws_channel_id` NOT NULL) |
| `self_sale` | Envio de fatura / proposta sem chat |

## Colunas

| Coluna | Tipo | Not null | Descrição |
|--------|------|----------|-----------|
| `id` | bigserial | sim | PK |
| `cliente_token` | varchar(255) | sim | Token do lead; ligado ao chat |
| `nome` | varchar(100) | sim | Nome |
| `email` | varchar(255) | sim | E-mail |
| `telefone` | varchar(20) | sim | Telefone |
| `cep` | varchar(8) | sim | CEP |
| `estado` | varchar(50) | não | UF |
| `cidade` | varchar(100) | não | Cidade |
| `uc_codigo_instalacao` | varchar(50) | não | UC (versões antigas da LP) |
| `concessionaria` | varchar(50) | não | Concessionária |
| `progress` | int4 | não | **Descontinuado** — ignorar |
| `submitted_at` | timestamptz | não | Envio do form |
| `ws_channel_id` | varchar(255) | não | Canal chat; NULL = self sale |
| `ws_token` | text | não | Token WS |
| `created_at` | timestamptz | sim | Criação |
| `updated_at` | timestamptz | sim | Atualização |
| `latitude`, `longitude`, `geo_ref` | — | Geo quando cep+numero |
| `cpfcnpj` | text | não | CPF/CNPJ |
| `numero` | varchar(10) | não | Número do endereço |
| `utm_source` … `utm_term` | varchar(200) | não | Atribuição MKT |

## Chaves normalizadas (KPI / match)

Usadas no Node-RED (`clientes_all`):

| Chave | Expressão |
|-------|-----------|
| `email_norm` | `NULLIF(lower(trim(email)), '')` |
| `cpf_norm` | `NULLIF(f_str_numero(cpfcnpj), '')` |
| `uc_norm` | `NULLIF(trim(uc_codigo_instalacao), '')` |
| `cep_num_key` | `cep \|\| '#' \|\| numero` quando ambos existem |

Função **`f_str_numero`** — normaliza CPF/CNPJ para match.

## Deduplicação (dashboard)

1. Unir `clientes` + `contatos_exclusivos` → `leads_base_*`
2. Atribuir `cohorte`
3. Com email: `DISTINCT ON (email_norm)` — **último** (`created_at DESC`, `lead_key DESC`)
4. Sem email: mantém todas as linhas

`lead_key`: `'cliente:' || id` ou `'contato:' || id`

## Relacionamentos

| Entidade | Ligação |
|----------|---------|
| `leads.clientes_contatos` | Pré-form Self Sale; email igual quando converte |
| `leads.chat_messages` | `channel_id = ws_channel_id` |
| `public.propostas` | Match CPF, cep#numero, email — [regra-cliente-match-proposta-venda](../SQL/regra-cliente-match-proposta-venda.sql) |
| `public.vendas` | Via proposta / CPF / `public.clientes` |
| `public.clientes` | Cliente assinado na base (proposta assinada) |

## SQL relacionado

- `SQL/regra-cliente-lead-unificacao.sql`
- `SQL/regra-cliente-match-proposta-venda.sql`
- `SQL/queries-canonicas-clientes.sql`
- `SQL/dash-kpis-clientes.sql`
