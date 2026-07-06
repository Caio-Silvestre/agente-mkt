# Agente Comercial — Marketing

Base de conhecimento para medir desempenho de aquisição (Lead Lex + Lead Cliente) — energia solar.

**Comece por:** [SUMARIO.md](SUMARIO.md)

## Estrutura do repositório

```text
agente-mkt/
├── SUMARIO.md              ← índice principal
├── docs/                   ← paridade, roadmap, mapas KPI, auditoria
├── Context/
│   ├── compartilhado/      ← chat, propostas, vendas, regras agente
│   ├── lex/                ← funil vendedor
│   └── cliente/            ← funil consumidor
├── SQL/
│   ├── compartilhado/
│   ├── lex/
│   ├── cliente/
│   └── auditoria/          ← validação KPI a KPI
└── NodeRED/
    ├── cliente/            ← produção v2
    └── lex/experimental/   ← KPI Lex — validar antes de deploy
```

| Pasta | Conteúdo |
|-------|----------|
| [docs/](docs/README.md) | Checklist paridade, roadmap, mapas KPI, guia auditoria |
| [Context/](Context/README.md) | Domínio: tabelas, fluxos, definições |
| [SQL/](SQL/README.md) | Regras e queries DBeaver |
| [NodeRED/](NodeRED/README.md) | Function nodes do CRM |

## Como contribuir

1. **Context** — novo `.md` na subpasta do funil (`lex/`, `cliente/` ou `compartilhado/`)
2. **SQL** — nova regra em `SQL/<funil>/regra-*.sql`
3. **Paridade** — atualizar [docs/checklist-paridade.md](docs/checklist-paridade.md)

**Regra obrigatória:** “lead” sem tipo → perguntar Lex ou Cliente — [Context/compartilhado/regras-agente.md](Context/compartilhado/regras-agente.md)
