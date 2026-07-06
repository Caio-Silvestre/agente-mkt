# Node-RED — Lead Cliente (produção v2)

Scripts **autocontidos** para colar inteiros em function nodes (sem `require`).

## Arquivos para deploy

| Arquivo | Uso no Node-RED |
|---------|-----------------|
| [kpi-lead-clientes.js](./kpi-lead-clientes.js) | Dashboard KPIs período A/B/dia + atendimento RT |
| [lista-lead-clientes.js](./lista-lead-clientes.js) | Lista paginada `newClientes` |
| [export-lead-clientes.js](./export-lead-clientes.js) | Export planilha |
| [funil-pizza-lead-clientes.js](./funil-pizza-lead-clientes.js) | Funil + pizzas UTM |

**Como instalar:** abra o function node → apague o conteúdo → cole o arquivo `.js` inteiro → deploy.

## Manutenção

| Arquivo | Papel |
|---------|--------|
| [lib/buildClienteMatchSql.js](./lib/buildClienteMatchSql.js) | Referência SQL builders |
| [scripts/inline-lib.js](./scripts/inline-lib.js) | Regenera KPI + lista |

```bash
cd NodeRED/cliente && node scripts/inline-lib.js
```

## Equivalentes DBeaver

`SQL/cliente/dash-kpis-clientes-dbeaver*.sql`, `SQL/cliente/lista-lead-clientes-dbeaver*.sql`

## Referências

- [docs/mapas-kpis/clientes.md](../../docs/mapas-kpis/clientes.md)
- [Context/cliente/match-kpis-clientes.txt](../../Context/cliente/match-kpis-clientes.txt)
