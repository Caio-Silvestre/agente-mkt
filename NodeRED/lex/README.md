# Node-RED — Lead Lex (experimental)

**Status: experimental** — não substituir o script em produção no CRM até validar paridade.

| Arquivo | Uso |
|---------|-----|
| [experimental/kpi-lead-lex.js](./experimental/kpi-lead-lex.js) | KPI Lex v2 (function node) |

## Validação antes do deploy

1. Ajustar período em `SQL/lex/dash-kpis-lex-dbeaver-resumo.sql`
2. Comparar com JSON deste script
3. Rodar queries em `SQL/auditoria/lex/kpi-*.sql` para KPIs divergentes
4. Marcar checklist em [docs/checklist-paridade.md](../docs/checklist-paridade.md)

## Payload

```json
{
  "startDate": "2026-06-01",
  "endDate": "2026-06-30",
  "compareEnabled": false
}
```

## Referências

- Definição: [Context/lex/kpis-lex-dashboard.md](../Context/lex/kpis-lex-dashboard.md)
- Mapa KPIs: [docs/mapas-kpis/lex.md](../docs/mapas-kpis/lex.md)
- Match: [Context/lex/match-kpis-lex.txt](../Context/lex/match-kpis-lex.txt)
