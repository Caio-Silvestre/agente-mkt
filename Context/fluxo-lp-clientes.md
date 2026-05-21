# Fluxo LP — captação de Lead Cliente

Várias versões de LP; dois fluxos principais.

## 1. Fluxo Lex (atendimento vendedor)

Cliente na LP escolhe **falar com um Lex**.

| Etapa | Onde salva |
|-------|------------|
| Formulário (nome, email, cep, número; versões antigas com UC, CPF) | `leads.clientes` |
| Chat com vendedor | `ws_channel_id` **preenchido** |

**Identificação:** `leads.clientes.ws_channel_id IS NOT NULL` → cohorte **`lex`** no dash.

## 2. Fluxo Self Sale (fatura / proposta automática)

Cliente envia **própria fatura** e gera proposta.

| Etapa | Onde salva |
|-------|------------|
| 1º form — só celular + email (token para enviar fatura) | `leads.clientes_contatos` |
| Form principal — confirmação dos dados da proposta | `leads.clientes` |

**Identificação:** `ws_channel_id IS NULL` → cohorte **`self_sale`**.

- Email/telefone do contato = mesmo do `clientes` (valor levado de um form para o outro).
- Contatos que **não** evoluíram para `clientes` entram só como `clientes_contatos` (exclusivos).

## Chat

- `ws_channel_id` = canal WebSocket = `chat_messages.channel_id`
- `cliente_token` em `leads.clientes` ≈ `token_cliente` em `chat_messages`
- Escopo: [chat_messages.md](./chat_messages.md) — partir de `leads.clientes`, não de contatos.

## Geo

`geo_ref` / lat-long quando há **cep + numero** — roteirização do Lex mais próximo.

## Coluna descontinuada

`progress` — régua de comunicação; **ignorar**.
