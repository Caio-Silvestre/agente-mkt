# Agente Comercial — Marketing

Base de conhecimento para um agente de IA comercial focado em marketing.

**Comece por:** [SUMARIO.md](SUMARIO.md) — mapa de tabelas, regras e links para todos os arquivos.

| Pasta | Conteúdo |
|-------|----------|
| `SQL/` | Queries de exemplo e regras de negócio isoladas (joins, unificação de leads, UTMs, Lex, etc.) |
| `Context/` | Documentação em Markdown: tabelas, colunas, origem dos dados e fluxos que alimentam cada fonte |

## Como contribuir

1. **Context** — Para cada tabela ou fonte, crie um `.md` em `Context/` (use `_template-tabela.md` como base).
2. **SQL** — Para cada regra ou query de dashboard, adicione um `.sql` em `SQL/` com comentários que expliquem a regra.

O agente deve consultar `Context/` para entender o domínio e `SQL/` para padrões de consulta alinhados às dashboards do CRM (Node-RED).

**Regra obrigatória:** se a pergunta citar “lead” sem especificar Lex ou Cliente, o agente deve **perguntar qual funil** antes de consultar — ver [Context/regras-agente.md](Context/regras-agente.md).
