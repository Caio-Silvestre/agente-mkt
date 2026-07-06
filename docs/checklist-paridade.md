# Checklist de paridade

Garante que **Context** (definição), **SQL** (regra) e **Node-RED** (produção) digam a mesma coisa.

Marque ✅ quando os três estiverem alinhados na mesma versão (v2).

---

## Lead Cliente — produção ✅

| Artefato | Caminho | Versão | Status |
|----------|---------|--------|--------|
| Definição KPIs | [Context/cliente/kpis-clientes-dashboard.md](../Context/cliente/kpis-clientes-dashboard.md) | v2 | ✅ |
| Match por KPI | [Context/cliente/match-kpis-clientes.txt](../Context/cliente/match-kpis-clientes.txt) | v2 | ✅ |
| Regra unificação | [SQL/cliente/regra-cliente-lead-unificacao.sql](../SQL/cliente/regra-cliente-lead-unificacao.sql) | v2 | ✅ |
| Regra match | [SQL/cliente/regra-cliente-match-proposta-venda.sql](../SQL/cliente/regra-cliente-match-proposta-venda.sql) | v2 | ✅ |
| KPI Node-RED | [NodeRED/cliente/kpi-lead-clientes.js](../NodeRED/cliente/kpi-lead-clientes.js) | v2 | ✅ |
| Lista Node-RED | [NodeRED/cliente/lista-lead-clientes.js](../NodeRED/cliente/lista-lead-clientes.js) | v2 | ✅ |
| Export Node-RED | [NodeRED/cliente/export-lead-clientes.js](../NodeRED/cliente/export-lead-clientes.js) | v2 | ✅ |
| Funil/pizza Node-RED | [NodeRED/cliente/funil-pizza-lead-clientes.js](../NodeRED/cliente/funil-pizza-lead-clientes.js) | v2 | ✅ |
| Lib match (ref.) | [NodeRED/cliente/lib/buildClienteMatchSql.js](../NodeRED/cliente/lib/buildClienteMatchSql.js) | v2 | ✅ |
| SQL DBeaver JSON | [SQL/cliente/dash-kpis-clientes-dbeaver.sql](../SQL/cliente/dash-kpis-clientes-dbeaver.sql) | v2 | ✅ |
| SQL DBeaver resumo | [SQL/cliente/dash-kpis-clientes-dbeaver-resumo.sql](../SQL/cliente/dash-kpis-clientes-dbeaver-resumo.sql) | v2 | ✅ |
| SQL lista DBeaver | [SQL/cliente/lista-lead-clientes-dbeaver.sql](../SQL/cliente/lista-lead-clientes-dbeaver.sql) | v2 | ✅ |
| Auditoria por KPI | [SQL/auditoria/cliente/](../SQL/auditoria/cliente/) | v2 | ✅ |
| Tempos canônicos | [SQL/cliente/queries-canonicas-clientes.sql](../SQL/cliente/queries-canonicas-clientes.sql) | v2 | ⚠️ validar âncora `datavenda` |

### Ao alterar Lead Cliente

- [ ] Editar `NodeRED/cliente/lib/buildClienteMatchSql.js`
- [ ] Rodar `cd NodeRED/cliente && node scripts/inline-lib.js` (regenera KPI + lista)
- [ ] Atualizar `funil-pizza-lead-clientes.js` e `export-lead-clientes.js` se compartilham match
- [ ] Espelhar em `SQL/cliente/dash-kpis-clientes-dbeaver*.sql`
- [ ] Atualizar `Context/cliente/match-kpis-clientes.txt` e `kpis-clientes-dashboard.md`
- [ ] Atualizar queries em `SQL/auditoria/cliente/` afetadas
- [ ] Conferir [mapa KPIs](./mapas-kpis/clientes.md)

---

## Lead Lex — experimental ⚠️

| Artefato | Caminho | Versão | Status |
|----------|---------|--------|--------|
| Definição KPIs | [Context/lex/kpis-lex-dashboard.md](../Context/lex/kpis-lex-dashboard.md) | v2 doc | ✅ |
| Match por KPI | [Context/lex/match-kpis-lex.txt](../Context/lex/match-kpis-lex.txt) | v2 | ✅ |
| Regra dedup | [SQL/lex/regra-lex-lead-dedup-key.sql](../SQL/lex/regra-lex-lead-dedup-key.sql) | v2 | ✅ |
| Regra join users | [SQL/lex/regra-lex-join-users.sql](../SQL/lex/regra-lex-join-users.sql) | v2 | ✅ |
| KPI Node-RED | [NodeRED/lex/experimental/kpi-lead-lex.js](../NodeRED/lex/experimental/kpi-lead-lex.js) | v2 | ⚠️ **experimental** |
| SQL DBeaver JSON | [SQL/lex/dash-kpis-lex-dbeaver.sql](../SQL/lex/dash-kpis-lex-dbeaver.sql) | v2 | ✅ |
| SQL DBeaver resumo | [SQL/lex/dash-kpis-lex-dbeaver-resumo.sql](../SQL/lex/dash-kpis-lex-dbeaver-resumo.sql) | v2 | ✅ |
| Auditoria comparativa | [SQL/auditoria/lex/dash-kpis-lex-dbeaver-auditoria.sql](../SQL/auditoria/lex/dash-kpis-lex-dbeaver-auditoria.sql) | v2 | ✅ |
| Auditoria por KPI | [SQL/auditoria/lex/](../SQL/auditoria/lex/) | v2 | ✅ |
| Tempos canônicos | [SQL/lex/queries-canonicas-lex.sql](../SQL/lex/queries-canonicas-lex.sql) | Q7 | ⚠️ `vendas.created_at` vs `datavenda` |

### Ao alterar Lead Lex

- [ ] Validar resumo DBeaver vs script experimental
- [ ] **Não** deployar no CRM até checklist Lex ficar ✅
- [ ] Atualizar `Context/lex/match-kpis-lex.txt`
- [ ] Atualizar `SQL/auditoria/lex/` afetadas
- [ ] Conferir [mapa KPIs](./mapas-kpis/lex.md)

---

## Compartilhado (ambos funis)

| Artefato | Caminho | Status |
|----------|---------|--------|
| Escopo chat | [SQL/compartilhado/regra-chat-escopo.sql](../SQL/compartilhado/regra-chat-escopo.sql) | ✅ |
| Atendimento chat | [SQL/compartilhado/regra-chat-atendimento.sql](../SQL/compartilhado/regra-chat-atendimento.sql) | ✅ |
| users → vendas | [SQL/compartilhado/regra-user-vendas-propostas.sql](../SQL/compartilhado/regra-user-vendas-propostas.sql) | ✅ |
| Chat (doc) | [Context/compartilhado/chat_messages.md](../Context/compartilhado/chat_messages.md) | ✅ |
| Propostas (doc) | [Context/compartilhado/propostas.md](../Context/compartilhado/propostas.md) | ✅ |
| Vendas (doc) | [Context/compartilhado/vendas.md](../Context/compartilhado/vendas.md) | ✅ |

---

## Teste rápido de paridade (mensal)

1. Ajustar datas em `cfg` / payload JSON (mesmo período).
2. Rodar resumo DBeaver do funil.
3. Comparar com dashboard Node-RED.
4. Se divergir: [auditoria/README.md](./auditoria/README.md) → query individual do KPI.

| Funil | Resumo DBeaver |
|-------|----------------|
| Cliente | `SQL/cliente/dash-kpis-clientes-dbeaver-resumo.sql` |
| Lex | `SQL/lex/dash-kpis-lex-dbeaver-resumo.sql` |
