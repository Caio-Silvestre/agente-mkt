# public.propostas

## Propósito

Propostas comerciais geradas por Lex no app (cliente final / energia solar).

## Ligação com vendedor

```sql
public.users.codigo = public.propostas.codigovendedor
```

## Ligação com venda

| Regra | Campo |
|-------|--------|
| Chave com `vendas` | `propostas.codigoproposta = vendas.codigoproposta` |
| Proposta **virou venda** | `propostas.venda = true` |

Quando `venda = true`, existe venda associada ao fluxo comercial (validar também em `vendas` para status e datas).

## Colunas principais

| Coluna | Tipo | Descrição |
|--------|------|-----------|
| `id` | serial4 | PK |
| `codigoproposta` | text | NOT NULL — chave com `vendas` |
| `codigovendedor` | text | = `users.codigo` |
| `venda` | bool | `true` = converteu em venda |
| `validade` | text | Validade |
| `created_at` | timestamp | Criação |
| `datavenda` | timestamp | Data da venda |
| `uc` | text | Unidade consumidora |
| `valortotalapagar`, `valorfaturavel`, `valorfaturaatual`, `valorfaturanova` | text | Valores |
| `nome_concessionaria`, `numero_fases`, `subgrupo`, etc. | text | Dados técnicos |
| `dados_cliente`, `cliente_complemento`, `media_historico_consumo` | jsonb | Cliente / consumo |
| `codigo_cliente` | text | Cliente |
| `cep`, `rua`, `numero`, `bairro`, `cidade`, `estado`, `complemento` | text | Endereço |
| `proposta_tecnica_gerada` | bool | PT gerada |
| `data_geracao_proposta_tecnica` | timestamp | Data PT |

## Uso em analytics (Growth / desempenho Lex)

- **Propostas por vendedor** no período: filtrar `created_at` (ou `datavenda` conforme pergunta).
- **Taxa proposta → venda:** propostas com `venda = true` / total propostas do `codigovendedor`.
- Cruzar com lead Lex: `consultores_lex` → `users` → `propostas`.

## SQL relacionado

- `SQL/regra-user-vendas-propostas.sql`
