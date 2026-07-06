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

## Uso em analytics

### Lead Lex (vendedor)

- `users.codigo = propostas.codigovendedor`
- Cruzar: `consultores_lex` → `users` → `propostas`

### Lead Cliente (consumidor)

Match com `leads.clientes` (prioridade no dash):

| rank | Campo |
|------|--------|
| 1 | `f_str_numero(cpfcnpj)` = JSON `dados_cliente` / `cliente_complemento` → `cpfCnpj` |
| 2 | `cep \|\| '#' \|\| numero` |
| 3 | `email_norm` em JSON |

Ver `SQL/regra-cliente-match-proposta-venda.sql`.

- **`venda = true`** → converteu; status fino em `vendas.status` (ex. LIBERADA).
- **`datavenda`** — âncora para tempo lead → venda ([queries-canonicas-clientes.md](../cliente/queries-canonicas-clientes.md)).

## SQL relacionado

- `SQL/regra-user-vendas-propostas.sql`
