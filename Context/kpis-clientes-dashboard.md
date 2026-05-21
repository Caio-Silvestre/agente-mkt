# KPIs Lead Cliente — dashboard (Node-RED)

SQL índice: `SQL/dash-kpis-clientes.sql`  
Match proposta/venda: `SQL/regra-cliente-match-proposta-venda.sql`

## Parâmetros

| Parâmetro | Filtro |
|-----------|--------|
| `startDate` / `endDate` | Período A em `c`, `ct`, `p`, `v` |
| `startDate2` / `endDate2` | Período B |
| Dia | `created_at` no dia corrente (`params`) |

## Base de leads

```text
clientes_all (leads.clientes normalizado)
  ∪ contatos_exclusivos (clientes_contatos sem email já em clientes)
  → leads_coorte_* (cohorte lex | self_sale)
  → leads_canonical_* (dedup email, último registro)
```

## Coortes

| `cohorte` | Condição |
|-----------|----------|
| `lex` | `ws_channel_id IS NOT NULL` |
| `self_sale` | `ws_channel_id IS NULL` |

## KPIs por período (A / B / dia)

Cada coorte expõe:

| KPI | Definição |
|-----|-----------|
| `total_leads` | Antes da dedup email (`leads_total_por_coorte`) |
| `leads_unicos` | Com `email_norm`, após dedup |
| `propostas_geradas` | Lead com `total_propostas > 0` (match canônico) |
| `vendas_realizadas` | `tem_venda` — status não cancelado (`NOT ILIKE '%CANCEL%'`) |
| `vendas_liberadas` | `tem_liberada` — `LIBERADA` ou `LIBERADO` |
| `vendas_canceladas` | `tem_cancelada` |

Estrutura JSON: `periodoA.self_sale`, `periodoA.by_lex`, idem B e `numerosDia`.

## Match proposta (prioridade)

| rank | Regra |
|------|--------|
| 1 | `cpf_norm` = `f_str_numero(propostas.dados_cliente->>'cpfCnpj')` ou `cliente_complemento->>'cpfCnpj'` |
| 2 | `cep_num_key` = `propostas.cep \|\| '#' \|\| propostas.numero` |
| 3 | `email_norm` = email em JSON (`dados_cliente` / `cliente_complemento`) |

**Proposta canônica por lead:** prioriza `venda = true`, depois menor `match_rank`, depois `created_at DESC`.

## Match venda

| rank | Regra |
|------|--------|
| 1 | CPF lead = `vendas.cpfcnpj` |
| 2 | Via `public.clientes.codigoproposta` |
| 3 | CEP+numero via `public.clientes` → `vendas` |

Status agregado por `codigoproposta`: CANCEL > LIBERADA > VENDA genérica.

## Atendimento (tempo real + período)

| KPI | Lógica |
|-----|--------|
| `sem_atendimento` / `em_atendimento` | RT — `canais_realtime` (última msg `is_online`) |
| `encerrado_sem_atendimento_periodo` | Coorte `lex`, `teve_lex` falso |
| `atendidos_periodo` | Coorte `lex`, `teve_lex` verdadeiro |
| `atendidos_periodo_com_proposta` | Atendido + proposta |
| `atendidos_periodo_com_venda` | Atendido + venda |
| `atendidos_periodo_com_venda_liberada` | Atendido + liberada |

**Legado:** `teve_lex := EXISTS (id_lex IS NOT NULL)` — alinhar a `lex_interagiu` quando migrar (ver [chat_messages.md](./chat_messages.md)).

Escopo chat: apenas leads com `cohorte = 'lex'` e `ws_channel_id`.

## Apontamentos

1. `chat_messages` RT **não** filtra por `leads.clientes` — risco de mistura com canais Lex vendedor; validar se canais são disjoint.
2. Contatos exclusivos inflam `total_leads` self_sale sem form completo.
3. Leads sem email não entram em `leads_unicos` mas contam em `total_leads`.
