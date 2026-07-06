# public.clientes

## Propósito

**Clientes cadastrados na base** após assinatura / fechamento — não confundir com `leads.clientes` (captação MKT).

Indica que a proposta foi **assinada** e o cliente está no CRM operacional.

## Ligação com lead de captação

Usado no dash de Lead Cliente para match com `leads.clientes`:

| Prioridade | Join |
|------------|------|
| 1 CPF | `f_str_numero(leads.cpfcnpj) = f_str_numero(public.clientes.cpfcnpj)` |
| 2 CEP + número | `cep \|\| '#' \|\| numero` em ambos |
| 3 E-mail | `email_norm` = `lower(trim(public.clientes.email))` |

Depois usa `public.clientes.codigoproposta` para ligar a `vendas`.

## Colunas usadas no Node-RED

*(Schema completo no banco — abaixo o que o KPI utiliza)*

| Coluna | Uso |
|--------|------|
| `id` | Desempate |
| `cpfcnpj` | Match com lead |
| `cep`, `numero` | Match `cep_num_key` |
| `codigoproposta` | Bridge → `vendas` |
| `created_at` | Desempate proposta canônica |

## vs `propostas.venda`

| Sinal | Significado |
|-------|-------------|
| `propostas.venda = true` | Proposta converteu em venda |
| Registro em `public.clientes` | Cliente assinado na base |

Para **status** (LIBERADA, cancelada) → sempre consultar `public.vendas.status` via `codigoproposta`.

## SQL

`SQL/regra-cliente-match-proposta-venda.sql`
