# Queries canônicas — Lead Lex

SQL executável: [SQL/queries-canonicas-lex.sql](../SQL/queries-canonicas-lex.sql)

Objetivo: o agente (e analistas) usarem **a mesma âncora temporal** conforme a pergunta — sem misturar `created_at` do lead com `datacadastro` ou com a 1ª proposta/venda.

## Qual data usar?

| Pergunta de negócio | Início (A) | Fim (B) | Coluna no resultado |
|---------------------|------------|---------|---------------------|
| Tempo do **lead até virar Lex** | `consultores_lex.created_at` | `users.datacadastro` | `dias_lead_ate_cadastro` |
| Tempo **após cadastro** até 1ª **proposta** | `users.datacadastro` | `MIN(propostas.created_at)` | `dias_cadastro_ate_primeira_proposta` |
| Tempo **após cadastro** até 1ª **venda** | `users.datacadastro` | `MIN(vendas.created_at)` não cancelada | `dias_cadastro_ate_primeira_venda` |
| Tempo **após cadastro** até 1ª **LIBERADA** | `users.datacadastro` | `MIN(vendas.created_at)` `status = 'LIBERADA'` | `dias_cadastro_ate_primeira_venda_liberada` |
| Tempo do **lead até 1ª proposta** (funil cheio) | `lead.created_at` | `MIN(propostas.created_at)` | `dias_lead_ate_primeira_proposta` |
| Tempo do **lead até 1ª venda** (funil cheio) | `lead.created_at` | `MIN(vendas.created_at)` ou `MIN(propostas.datavenda)` | `dias_lead_ate_primeira_venda` |

> **Dashboard KPI (`NodeRED/kpi-lead-lex.js`):** `lexVendendo` e `vendasDeLeads` usam **`propostas.datavenda`** (JOIN em `vendas.codigoproposta`), alinhado ao KPI Cliente v2. As queries canônicas de latência abaixo ainda podem usar `vendas.created_at` — validar com o time qual âncora usar em análises ad hoc.

**Regra prática**

- Fala em **"depois de cadastrar"** → ancora em **`datacadastro`**.
- Fala em **"desde o lead / campanha"** → ancora em **`lead.created_at`**.
- Fala em **"venda de verdade / faturando"** → filtra **`status = 'LIBERADA'`**.
- Volume de vendas → exclui cancelada (`status IS DISTINCT FROM 'CANCELADO'`).

## Pré-requisitos (sempre)

1. **Lead deduplicado** — `lead_dedup_key`, último registro no período ([regra-lex-deduplicacao](../SQL/regra-lex-deduplicacao.sql)).
2. **Match user** — e-mail ou `branchio_code` ([regra-lex-join-users](../SQL/regra-lex-join-users.sql)).
3. **Proposta/venda** — `users.codigo` = `codigovendedor` ([regra-user-vendas-propostas](../SQL/regra-user-vendas-propostas.sql)).
4. Eventos após a âncora — `primeira_*_at >=` data de início (evita proposta anterior a outro cadastro).

## Queries no arquivo SQL

| ID | Nome | Uso |
|----|------|-----|
| Q1 | Lead → cadastro | Ativação |
| Q2 | Cadastro → 1ª proposta | Produtividade inicial |
| Q3 | Cadastro → 1ª venda | Time-to-revenue |
| Q4 | Cadastro → 1ª LIBERADA | Resultado operacional |
| Q5 | Lead → 1ª proposta | Funil MKT completo |
| Q6 | Lead → 1ª venda | Funil MKT completo |
| **Q7** | **Todas as latências por lead** | **Padrão para o agente** |
| Q8 | Mediana por `utm_campaign` | Comparar campanhas |

## Parâmetros

- `:data_inicio`, `:data_fim` — filtram **`created_at` do lead** na dedup (coorte de captação).
- Para medir Lex cadastrados em um mês, use o mesmo intervalo ou filtre `user_datacadastro` na camada externa.

## O que o agente não deve fazer

- Usar `register_app` como data de cadastro.
- Calcular tempo com `MAX(created_at)` em vez de `MIN` para “primeira” proposta/venda.
- Medir tempo em `chat_messages` quando a pergunta é proposta/venda (salvo pergunta explícita de atendimento).
