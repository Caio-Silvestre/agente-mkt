# leads.clientes_contatos

## Propósito

**Primeiro passo** do fluxo **Self Sale** na LP: captura mínima (email + telefone) para gerar token e permitir envio da fatura.

Não tem chat (`ws_channel_id` sempre ausente neste estágio).

## Colunas

| Coluna       | Tipo         | Descrição       |
| ------------ | ------------ | --------------- |
| `id`         | bigserial    | PK              |
| `telefone`   | varchar(20)  | Celular         |
| `email`      | varchar(255) | E-mail          |
| `created_at` | timestamp    | Default `now()` |

## Relacionamento com `leads.clientes`

- No Self Sale, email/telefone são **replicados** no form principal de `clientes`.
- No KPI, entram **contatos exclusivos**: email que **não** existe em `leads.clientes` no momento da query (`contatos_exclusivos`).

## Uso em analytics

Unificados com `clientes` na base de leads do dash:

```text
lead_key = 'contato:' || id
cohorte = self_sale (origem implícita `LP`, sem `ws_channel_id`)
```

Ver [kpis-clientes-dashboard.md](./kpis-clientes-dashboard.md).
