# Mapa de KPIs — Lead Cliente

Referência rápida: nome JSON → definição → arquivos.

**Match detalhado:** [Context/cliente/match-kpis-clientes.txt](../../Context/cliente/match-kpis-clientes.txt)  
**Definição completa:** [Context/cliente/kpis-clientes-dashboard.md](../../Context/cliente/kpis-clientes-dashboard.md)  
**Auditoria individual:** [SQL/auditoria/cliente/](../../SQL/auditoria/cliente/)

---

## Parâmetros

| Parâmetro                 | Uso                                      |
| ------------------------- | ---------------------------------------- |
| `startDate` / `endDate`   | Período A — lead, proposta e `datavenda` |
| `startDate2` / `endDate2` | Período B                                |
| Dia                       | `created_at` no dia corrente             |

---

## Coortes

| `cohorte`   | Condição                    | Bloco JSON           |
| ----------- | --------------------------- | -------------------- |
| `self_sale` | Sem chat e `origem = 'LP'`  | `periodoA.self_sale` |
| `lex`       | Chat **ou** `origem <> 'LP'` | `periodoA.by_lex`    |

---

## KPIs por coorte (`periodoA` / `periodoB` / `numerosDia`)

| KPI JSON            | Definição                        | Match                       | SQL auditoria                                                                      |
| ------------------- | -------------------------------- | --------------------------- | ---------------------------------------------------------------------------------- |
| `total_leads`       | Antes da dedup                   | base unificada              | [kpi-total-leads.sql](../../SQL/auditoria/cliente/kpi-total-leads.sql)             |
| `leads_unicos`      | Com `lead_dedup_key`, após dedup | `COALESCE(email, telefone)` | [kpi-leads-unicos.sql](../../SQL/auditoria/cliente/kpi-leads-unicos.sql)           |
| `propostas_geradas` | Lead com `total_propostas > 0`   | CPF→CEP→email               | [kpi-propostas-geradas.sql](../../SQL/auditoria/cliente/kpi-propostas-geradas.sql) |
| `vendas_realizadas` | `tem_venda` (não cancelada)      | via `datavenda`             | [kpi-vendas-realizadas.sql](../../SQL/auditoria/cliente/kpi-vendas-realizadas.sql) |
| `vendas_liberadas`  | `tem_liberada`                   | idem                        | [kpi-vendas-liberadas.sql](../../SQL/auditoria/cliente/kpi-vendas-liberadas.sql)   |
| `vendas_canceladas` | `tem_cancelada`                  | idem                        | [kpi-vendas-canceladas.sql](../../SQL/auditoria/cliente/kpi-vendas-canceladas.sql) |

---

## Atendimento — tempo real

| KPI JSON          | Definição                             | SQL auditoria                                                                |
| ----------------- | ------------------------------------- | ---------------------------------------------------------------------------- |
| `sem_atendimento` | RT — canal online sem `lex_interagiu` | [kpi-atendimento-rt.sql](../../SQL/auditoria/cliente/kpi-atendimento-rt.sql) |
| `em_atendimento`  | RT — online com interação consultor   | idem                                                                         |

Escopo: canais de `leads.clientes.ws_channel_id`.

---

## Atendimento — período A

| KPI JSON                               | Definição                         | SQL auditoria                                                                                  |
| -------------------------------------- | --------------------------------- | ---------------------------------------------------------------------------------------------- |
| `encerrado_sem_atendimento_periodo`    | Coorte `lex`, NOT `lex_interagiu` | [kpi-atendidos-periodo.sql](../../SQL/auditoria/cliente/kpi-atendidos-periodo.sql)             |
| `atendidos_periodo`                    | Coorte `lex`, `lex_interagiu`     | idem                                                                                           |
| `atendidos_periodo_com_proposta`       | Atendido + proposta no período    | [kpi-atendidos-com-conversao.sql](../../SQL/auditoria/cliente/kpi-atendidos-com-conversao.sql) |
| `atendidos_periodo_com_venda`          | Atendido + `tem_venda`            | idem                                                                                           |
| `atendidos_periodo_com_venda_liberada` | Atendido + `tem_liberada`         | idem                                                                                           |

---

## Funil / pizza (payload separado)

Script: `NodeRED/cliente/funil-pizza-lead-clientes.js`

| Bloco             | Conteúdo                                  |
| ----------------- | ----------------------------------------- |
| `funis.clientes`  | Funil atribuído a leads canônicos         |
| `funis.baseGeral` | Totais operacionais (sem atribuição lead) |
| `pizzas`          | UTMs (5 dimensões)                        |

---

## Implementação

| Camada                   | Arquivo                                                          |
| ------------------------ | ---------------------------------------------------------------- |
| Node-RED KPI             | `NodeRED/cliente/kpi-lead-clientes.js`                           |
| Node-RED lista           | `NodeRED/cliente/lista-lead-clientes.js`                         |
| Lib match                | `NodeRED/cliente/lib/buildClienteMatchSql.js`                    |
| DBeaver JSON             | `SQL/cliente/dash-kpis-clientes-dbeaver.sql`                     |
| DBeaver resumo           | `SQL/cliente/dash-kpis-clientes-dbeaver-resumo.sql`              |
| Diagnóstico zeros        | `SQL/cliente/dash-kpis-clientes-dbeaver-diagnostico.sql`         |
| Audit LIBERADAS (linhas) | `SQL/auditoria/cliente/dash-kpis-clientes-dbeaver-auditoria.sql` |

---

## Chaves e âncoras

| Conceito            | Expressão                                      |
| ------------------- | ---------------------------------------------- |
| Base                | `clientes` ∪ contatos exclusivos               |
| `lead_dedup_key`    | `COALESCE(email_norm, telefone_norm)`          |
| Match proposta      | rank 1 CPF → 2 CEP#num → 3 email               |
| Match venda         | CPF direto \| via `public.clientes` \| CEP+num |
| Âncora venda        | `propostas.datavenda`                          |
| Proposta no período | `propostas.created_at`                         |
