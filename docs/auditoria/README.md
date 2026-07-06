# Auditoria de KPIs

Como validar **um KPI por vez** quando o número do dashboard não bate com a expectativa.

---

## Fluxo recomendado

```text
1. Confirmar período (datas em cfg ou payload JSON)
2. Rodar resumo DBeaver do funil
3. Identificar qual KPI divergiu
4. Rodar SQL individual desse KPI (pasta auditoria/)
5. Se ainda divergir: query de detalhe (comentada no final do arquivo)
6. Consultar auditoria-mudancas-v2 para causas conhecidas v2
```

---

## Resumo vs individual

| Funil | Resumo (todos KPIs) | Pasta individual |
|-------|---------------------|------------------|
| Cliente | `SQL/cliente/dash-kpis-clientes-dbeaver-resumo.sql` | `SQL/auditoria/cliente/kpi-*.sql` |
| Lex | `SQL/lex/dash-kpis-lex-dbeaver-resumo.sql` | `SQL/auditoria/lex/kpi-*.sql` |

---

## Como usar cada `kpi-*.sql`

1. Abra o arquivo no DBeaver.
2. Ajuste `cfg` no topo (`start_a`, `end_a`).
3. Execute o bloco principal → retorna `kpi` + `valor`.
4. Para ver **quais linhas** compõem o número, descomente o bloco `DETALHE` no final.

---

## Índice — Lead Lex

| Arquivo | KPI JSON |
|---------|----------|
| [kpi-total-leads.sql](../SQL/auditoria/lex/kpi-total-leads.sql) | `totalLeads` |
| [kpi-leads-unicos.sql](../SQL/auditoria/lex/kpi-leads-unicos.sql) | `leadsUnicos` |
| [kpi-baixaram-app.sql](../SQL/auditoria/lex/kpi-baixaram-app.sql) | `baixaramApp` |
| [kpi-cadastro-realizado.sql](../SQL/auditoria/lex/kpi-cadastro-realizado.sql) | `cadastroRealizado` |
| [kpi-lex-atribuidos-gestor.sql](../SQL/auditoria/lex/kpi-lex-atribuidos-gestor.sql) | `lexAtribuidosGestor` |
| [kpi-lex-vendendo.sql](../SQL/auditoria/lex/kpi-lex-vendendo.sql) | `lexVendendo` |
| [kpi-vendas-de-leads.sql](../SQL/auditoria/lex/kpi-vendas-de-leads.sql) | `vendasDeLeads` |
| [kpi-atendimento-rt.sql](../SQL/auditoria/lex/kpi-atendimento-rt.sql) | `semAtendimento`, `emAtendimento` |
| [kpi-atendimento-periodo.sql](../SQL/auditoria/lex/kpi-atendimento-periodo.sql) | `atendido`, `semAtendimentoPeriodo`, `onlyCode`, … |
| [dash-kpis-lex-dbeaver-auditoria.sql](../SQL/auditoria/lex/dash-kpis-lex-dbeaver-auditoria.sql) | Comparativo legado vs v2 (dedup) |

---

## Índice — Lead Cliente

| Arquivo | KPI JSON |
|---------|----------|
| [kpi-total-leads.sql](../SQL/auditoria/cliente/kpi-total-leads.sql) | `total_leads` (por coorte) |
| [kpi-leads-unicos.sql](../SQL/auditoria/cliente/kpi-leads-unicos.sql) | `leads_unicos` |
| [kpi-propostas-geradas.sql](../SQL/auditoria/cliente/kpi-propostas-geradas.sql) | `propostas_geradas` |
| [kpi-vendas-realizadas.sql](../SQL/auditoria/cliente/kpi-vendas-realizadas.sql) | `vendas_realizadas` |
| [kpi-vendas-liberadas.sql](../SQL/auditoria/cliente/kpi-vendas-liberadas.sql) | `vendas_liberadas` |
| [kpi-vendas-canceladas.sql](../SQL/auditoria/cliente/kpi-vendas-canceladas.sql) | `vendas_canceladas` |
| [kpi-atendimento-rt.sql](../SQL/auditoria/cliente/kpi-atendimento-rt.sql) | `sem_atendimento`, `em_atendimento` |
| [kpi-atendidos-periodo.sql](../SQL/auditoria/cliente/kpi-atendidos-periodo.sql) | `atendidos_periodo`, `encerrado_sem_atendimento_periodo` |
| [kpi-atendidos-com-conversao.sql](../SQL/auditoria/cliente/kpi-atendidos-com-conversao.sql) | atendidos + proposta/venda/liberada |
| [dash-kpis-clientes-dbeaver-auditoria.sql](../SQL/auditoria/cliente/dash-kpis-clientes-dbeaver-auditoria.sql) | Linhas com venda LIBERADA |

---

## Diagnóstico rápido (número zerado)

| Funil | Arquivo |
|-------|---------|
| Cliente | `SQL/cliente/dash-kpis-clientes-dbeaver-diagnostico.sql` |

---

## Causas comuns (v2)

Ver [Context/compartilhado/auditoria-mudancas-v2.md](../Context/compartilhado/auditoria-mudancas-v2.md):

- Dedup Lex: email vs branchio (identidade partida)
- Dedup Cliente: telefone entrou na chave
- Venda: `datavenda` vs `created_at`
- Atendimento: `lex_interagiu` vs `id_lex IS NOT NULL`

**Mapas:** [lex.md](../mapas-kpis/lex.md) | [clientes.md](../mapas-kpis/clientes.md)
