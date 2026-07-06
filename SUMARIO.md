# Sumário — base de conhecimento Agente MKT

Guia rápido para humanos e para o agente de IA.

---

## Regra #1 do agente (obrigatória)

Pergunta menciona **“lead”** sem dizer **Lead Lex** ou **Lead Cliente**?

→ **Perguntar ao usuário** qual funil antes de consultar SQL.

| Tipo         | Tabela                                   |
| ------------ | ---------------------------------------- |
| Lead Lex     | `leads.consultores_lex`                  |
| Lead Cliente | `leads.clientes` (+ `clientes_contatos`) |

Detalhe: [Context/compartilhado/regras-agente.md](Context/compartilhado/regras-agente.md)

---

## Negócio

- Empresa vende **energia solar** (revenda).
- **Lead Lex** = captação de **futuro vendedor**.
- **Lead Cliente** = captação de **cliente final** — coortes `lex` / `self_sale`.
- Comparação: [Context/compartilhado/lex-vs-clientes.md](Context/compartilhado/lex-vs-clientes.md)

---

## Estrutura do repositório

```text
docs/           checklist, roadmap, mapas KPI, guia auditoria
Context/        compartilhado/ | lex/ | cliente/
SQL/            compartilhado/ | lex/ | cliente/ | auditoria/
NodeRED/        cliente/ (produção) | lex/experimental/
```

**Operacional:** [docs/checklist-paridade.md](docs/checklist-paridade.md) | [docs/roadmap.md](docs/roadmap.md) | [docs/obsoletos.md](docs/obsoletos.md)

---

## Mapas de KPIs

| Funil        | Mapa                                                       | Match detalhado                                                                    |
| ------------ | ---------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| Lead Lex     | [docs/mapas-kpis/lex.md](docs/mapas-kpis/lex.md)           | [Context/lex/match-kpis-lex.txt](Context/lex/match-kpis-lex.txt)                   |
| Lead Cliente | [docs/mapas-kpis/clientes.md](docs/mapas-kpis/clientes.md) | [Context/cliente/match-kpis-clientes.txt](Context/cliente/match-kpis-clientes.txt) |

**Auditoria KPI a KPI:** [docs/auditoria/README.md](docs/auditoria/README.md)

---

## Tabelas — documentação

| Tabela                    | Documento                                                                                |
| ------------------------- | ---------------------------------------------------------------------------------------- |
| `leads.consultores_lex`   | [Context/lex/consultores_lex.md](Context/lex/consultores_lex.md)                         |
| `leads.clientes`          | [Context/cliente/clientes.md](Context/cliente/clientes.md)                               |
| `leads.clientes_contatos` | [Context/cliente/clientes_contatos.md](Context/cliente/clientes_contatos.md)             |
| `leads.chat_messages`     | [Context/compartilhado/chat_messages.md](Context/compartilhado/chat_messages.md)         |
| `public.users`            | [Context/compartilhado/public.users.md](Context/compartilhado/public.users.md)           |
| `public.propostas`        | [Context/compartilhado/propostas.md](Context/compartilhado/propostas.md)                 |
| `public.vendas`           | [Context/compartilhado/vendas.md](Context/compartilhado/vendas.md)                       |
| `public.clientes` (CRM)   | [Context/cliente/public.clientes.md](Context/cliente/public.clientes.md)                 |
| KPIs Lex                  | [Context/lex/kpis-lex-dashboard.md](Context/lex/kpis-lex-dashboard.md)                   |
| KPIs Cliente              | [Context/cliente/kpis-clientes-dashboard.md](Context/cliente/kpis-clientes-dashboard.md) |

Visão geral: [Context/compartilhado/tipos-de-leads.md](Context/compartilhado/tipos-de-leads.md)

---

## Regras de ouro

### Lead Lex

| Tema       | Regra                                                                     |
| ---------- | ------------------------------------------------------------------------- |
| Cadastro   | `public.users` (não `register_app`)                                       |
| Dedup      | `lead_dedup_key` = e-mail **ou** `branchio_code`; último DESC             |
| Match user | e-mail ou `branchio_code`                                                 |
| Venda      | `propostas.datavenda`                                                     |
| Node-RED   | **Experimental** — [NodeRED/lex/experimental/](NodeRED/lex/experimental/) |

### Lead Cliente

| Tema     | Regra                                                  |
| -------- | ------------------------------------------------------ |
| Coortes  | `lex` (chat ou origem ≠ LP) / `self_sale` (sem chat e origem LP) |
| Dedup    | `COALESCE(email, telefone)`                            |
| Match    | CPF → cep#numero → email                               |
| Venda    | `propostas.datavenda` no período                       |
| Node-RED | **Produção v2** — [NodeRED/cliente/](NodeRED/cliente/) |

### Chat (ambos)

| Tema             | Regra                                      |
| ---------------- | ------------------------------------------ |
| Escopo           | Sempre `consultores_lex` **ou** `clientes` |
| Atendimento real | `lex_interagiu` (não só `id_lex`)          |

Detalhes completos: seções anteriores do histórico em [Context/compartilhado/auditoria-mudancas-v2.md](Context/compartilhado/auditoria-mudancas-v2.md)

---

## Por pergunta → onde olhar

| Pergunta                  | Onde                                                                                |
| ------------------------- | ----------------------------------------------------------------------------------- |
| Quantos leads Lex únicos? | [mapa KPIs Lex](docs/mapas-kpis/lex.md) → `kpi-leads-unicos.sql`                    |
| Lead virou cadastro Lex?  | [SQL/lex/regra-lex-join-users.sql](SQL/lex/regra-lex-join-users.sql)                |
| Lead atendido no chat?    | [chat_messages](Context/compartilhado/chat_messages.md)                             |
| Leads cliente por coorte? | [fluxo-lp-clientes](Context/cliente/fluxo-lp-clientes.md)                           |
| Lead cliente → venda?     | [ligacao-lead-cliente-conversao](Context/cliente/ligacao-lead-cliente-conversao.md) |
| Número divergiu?          | [docs/auditoria/README.md](docs/auditoria/README.md)                                |
| Arquivo obsoleto?         | [docs/obsoletos.md](docs/obsoletos.md)                                              |

---

## Status Node-RED

| Funil        | Status          | Script                                     |
| ------------ | --------------- | ------------------------------------------ |
| Lead Cliente | ✅ Produção v2  | `NodeRED/cliente/kpi-lead-clientes.js`     |
| Lead Lex     | ⚠️ Experimental | `NodeRED/lex/experimental/kpi-lead-lex.js` |

---

## Como contribuir

1. Contexto → `Context/<funil>/<tabela>.md`
2. Regra SQL → `SQL/<funil>/regra-*.sql`
3. Atualizar [checklist-paridade](docs/checklist-paridade.md) e [mapa KPIs](docs/mapas-kpis/)
4. Auditoria → `SQL/auditoria/<funil>/kpi-*.sql`
5. Atualizar este **SUMARIO.md**
