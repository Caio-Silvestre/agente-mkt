# Roadmap — agente-mkt

Prioridades para evoluir a base de conhecimento e as dashboards.

---

## Concluído recentemente

- [x] Estrutura de pastas por funil (`lex` / `cliente` / `compartilhado`)
- [x] KPI Lead Cliente v2 em produção (Node-RED + DBeaver + auditoria)
- [x] Documentação de match por KPI (`match-kpis-*.txt`)
- [x] Guia auditoria v2 ([auditoria-mudancas-v2](../Context/compartilhado/auditoria-mudancas-v2.md))
- [x] Checklist de paridade e mapas de KPIs
- [x] Queries individuais de auditoria por KPI

---

## Curto prazo (1–2 sprints)


| #   | Item                                  | Por quê                                               | Onde                                                             |
| --- | ------------------------------------- | ----------------------------------------------------- | ---------------------------------------------------------------- |
| 1   | **Validar e promover KPI Lex v2**     | Script ainda experimental                             | `NodeRED/lex/experimental/` → produção após paridade com DBeaver |
| 2   | **Alinhar queries canônicas Lex**     | Q7 usa `vendas.created_at`; dashboard usa `datavenda` | `SQL/lex/queries-canonicas-lex.sql`                              |
| 3   | **Corrigir links internos**           | Reorganização de pastas                               | `Context/*` cross-references                                     |
| 4   | **Schema completo `public.clientes`** | Doc usa colunas do KPI                                | `Context/cliente/public.clientes.md`                             |
| 5   | **UTMs LP Cliente**                   | Parcialmente “a documentar”                           | `Context/cliente/fluxo-lp-clientes.md`                           |


---

## Médio prazo (Growth / comercial)


| #   | Item                             | Lacuna atual                        | Referência                             |
| --- | -------------------------------- | ----------------------------------- | -------------------------------------- |
| 6   | Performance por `utm_campaign`   | Q8 Lex + cobertura UTM              | `queries-canonicas-lex.md`             |
| 7   | Receita / ticket médio           | `valorvenda` é text                 | `desempenho-lex-pos-cadastro.md`       |
| 8   | ROI campanha (spend × conversão) | Sem tabela de investimento em mídia | novo `Context/compartilhado/midia.md`? |
| 9   | Cohort lead → 1ª venda liberada  | Existe parcialmente                 | `lexVendendo`, tempos canônicos        |
| 10  | Dedup Lex fase 2                 | Identidade partida email↔branchio   | `auditoria-mudancas-v2.md` §2.2        |


---

## Longo prazo


| #   | Item                                                                        |
| --- | --------------------------------------------------------------------------- |
| 11  | Cursor rules (após Lex v2 validado)                                         |
| 12  | Automatizar teste de paridade (script que compara JSON DBeaver vs Node-RED) |
| 13  | Documentar APP cliente (se houver métricas fora do LP)                      |
| 14  | Integração spend (Meta/Google) para CAC por funil                           |


---

## Critérios de “pronto para produção” (Lex)

Antes de substituir o script legado no CRM:

1. [ ] `dash-kpis-lex-dbeaver-resumo` = JSON do `kpi-lead-lex.js` (mesmo período)
2. [ ] Todas as queries em `SQL/auditoria/lex/kpi-*.sql` batem com o resumo
3. [ ] Time de MKT validou números de junho/2026 (ou mês de referência)
4. [ ] Checklist de paridade Lex marcado ✅ em [checklist-paridade.md](./checklist-paridade.md)
5. [ ] Mover script de `experimental/` para `NodeRED/lex/`

---

## Como priorizar

```text
Bug número divergente  → auditoria por KPI → corrigir SQL/Node-RED → checklist
Nova métrica           → Context (definição) → SQL regra → Node-RED → mapa KPIs
Mudança de regra v2    → auditoria-mudancas-v2 + match-kpis + DBeaver
```

