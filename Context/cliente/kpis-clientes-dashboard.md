# KPIs Lead Cliente — dashboard (Node-RED v2)

SQL índice: `SQL/cliente/dash-kpis-clientes.sql`  
Script: `NodeRED/cliente/kpi-lead-clientes.js`  
Match: `SQL/cliente/regra-cliente-match-proposta-venda.sql`  
Lib compartilhada: `NodeRED/cliente/lib/buildClienteMatchSql.js`

**Guia da ligação lead → conversão:** [ligacao-lead-cliente-conversao.md](./ligacao-lead-cliente-conversao.md)

## Parâmetros

| Parâmetro                 | Filtro                                   |
| ------------------------- | ---------------------------------------- |
| `startDate` / `endDate`   | Período A — lead, proposta e `datavenda` |
| `startDate2` / `endDate2` | Período B                                |
| Dia                       | `created_at` no dia corrente (`params`)  |

## Base de leads

```text
leads.clientes ∪ contatos_exclusivos
  → leads_coorte_* (cohorte lex | self_sale)
  → leads_canonical_* (dedup `lead_dedup_key` = e-mail ou telefone, último registro)
```

Lista usa a **mesma** base canônica (`NodeRED/cliente/lista-lead-clientes.js`).

## Coortes

| `cohorte`   | Condição |
| ----------- | -------- |
| `lex`       | `ws_channel_id IS NOT NULL` **ou** `origem <> 'LP'` |
| `self_sale` | `ws_channel_id IS NULL` **e** `origem = 'LP'` |

KPIs de **atendimento no chat** continuam exigindo `ws_channel_id` (import `lp-lovable` entra em `by_lex` mas não em `atendidos_periodo`).

**Exclusão:** leads com `origem = 'coonecta'` são desconsiderados em toda a base (`leads_base`, lookups de email/telefone e chat RT).

## Match (proposta, public.clientes, venda)

| rank | Regra         |
| ---- | ------------- |
| 1    | `cpf_norm`    |
| 2    | `cep_num_key` |
| 3    | `email_norm`  |

### Proposta

- `p.created_at >= lead.created_at`
- `p.created_at` no período (KPI `propostas_geradas`)

### Venda

- Âncora: **`propostas.datavenda`** (venda sem `datavenda` não entra)
- `datavenda::date >= lead.created_at::date` (mesmo dia permitido)
- `datavenda` no período (conversão do período — KPI e lista)

### Venda canônica (lista / desempate)

1. Status `LIBERADA` / `LIBERADO`
2. Menor `match_rank`
3. `datavenda` DESC

Flags KPI (`vendas_flags`): `BOOL_OR` em todas as vendas válidas do lead no período.

| Flag            | Definição                |
| --------------- | ------------------------ |
| `tem_venda`     | status não cancelado     |
| `tem_liberada`  | `LIBERADA` ou `LIBERADO` |
| `tem_cancelada` | status contém `CANCEL`   |

## KPIs por período (A / B / dia)

Cada coorte expõe:

| KPI                 | Definição                                             |
| ------------------- | ----------------------------------------------------- |
| `total_leads`       | Antes da dedup email                                  |
| `leads_unicos`      | Com `lead_dedup_key` (e-mail ou telefone), após dedup |
| `propostas_geradas` | Lead com `total_propostas > 0`                        |
| `vendas_realizadas` | `tem_venda`                                           |
| `vendas_liberadas`  | `tem_liberada`                                        |
| `vendas_canceladas` | `tem_cancelada`                                       |

Estrutura JSON: `periodoA.self_sale`, `periodoA.by_lex`, idem B e `numerosDia`.

## Atendimento (tempo real + período)

| KPI                                    | Lógica                                   |
| -------------------------------------- | ---------------------------------------- |
| `sem_atendimento` / `em_atendimento`   | RT — canais **só** de `leads.clientes`   |
| `encerrado_sem_atendimento_periodo`    | Coorte `lex`, `lex_interagiu` falso      |
| `atendidos_periodo`                    | Coorte `lex`, `lex_interagiu` verdadeiro |
| `atendidos_periodo_com_proposta`       | Atendido + proposta no período           |
| `atendidos_periodo_com_venda`          | Atendido + venda no período              |
| `atendidos_periodo_com_venda_liberada` | Atendido + liberada no período           |

`lex_interagiu` = mensagem/anexo real do consultor (exclui eventos de sistema). Ver [chat_messages.md](../compartilhado/chat_messages.md).

## Migração vs legado

| Legado                            | v2                                    |
| --------------------------------- | ------------------------------------- |
| `teve_lex` (`id_lex IS NOT NULL`) | `lex_interagiu`                       |
| `v.created_at` no período         | `propostas.datavenda` no período      |
| Match PC lista CEP→CPF→email      | CPF→CEP→email (doc)                   |
| Lista sem dedup                   | `leads_canonical`                     |
| Chat RT global                    | Escopo `leads.clientes.ws_channel_id` |

## Apontamentos

1. Vendas sem linha em `propostas` com `datavenda` preenchido **não entram** nas métricas de conversão.
2. Contatos exclusivos inflam `total_leads` self_sale sem form completo.
3. Leads sem email não entram em `leads_unicos` mas contam em `total_leads`.
