# Lead Lex vs Lead Cliente

## Agente: “lead” genérico → perguntar

Se a pergunta **não** disser **Lead Lex** ou **Lead Cliente**, o agente **não escolhe tabela sozinho** — pergunta qual funil usar. Ver [regras-agente.md](./regras-agente.md).

---

## Termo “Lead Lex”

Quando o time fala **Lead Lex**, refere-se a **todo o domínio já documentado** para captação de **futuros vendedores**:

- Tabela `leads.consultores_lex`
- Funil LP / deeplink / APP / Branch
- Chat de onboarding (`chat_messages` escopado por `consultores_lex`)
- Cadastro em `public.users`
- Desempenho com `propostas` e `vendas` via `users.codigo`

**Não** misturar com lead de cliente final.

---

## Comparação em uma linha

| | **Lead Lex** | **Lead Cliente** |
|---|--------------|------------------|
| **Quem é** | Pessoa que quer **virar vendedor** (Lex) | Pessoa que quer **comprar / contratar energia solar** |
| **Objetivo de MKT** | Aquisição de canal de vendas | Aquisição de cliente final |
| **Tabela principal** | `leads.consultores_lex` | `leads.clientes` (+ `clientes_contatos` no self sale) |
| **“Conversão” principal** | Virar linha em `public.users` | Proposta → `venda` → `vendas` (LIBERADA) |
| **Chat** | Sim — onboarding Lex, `only_code`, etc. | Sim — via `clientes.ws_channel_id` |
| **Sem chat** | — | `clientes_contatos` *(fluxo separado)* |
| **APP** | APP dos **vendedores** | *(a documentar)* |
| **UTMs / LP** | LPs de captação Lex | LPs de captação cliente *(a documentar)* |

---

## O que é compartilhado (cuidado ao consultar)

| Recurso | Compartilhado? | Regra |
|---------|----------------|--------|
| `leads.chat_messages` | **Sim** | **Sempre** filtrar por `consultores_lex` **ou** `clientes` — senão mistura os funis |
| `public.propostas` / `public.vendas` | **Sim** | `codigovendedor` = Lex que vendeu; o **cliente final** está na proposta/venda, não na tabela `consultores_lex` |
| Schema `leads` | Sim | Tabelas diferentes por intenção |

Um **Lead Lex** que virou `users` pode **gerar** propostas/vendas para **clientes finais** — isso é desempenho do vendedor, não redefine o lead como “lead cliente”.

---

## Erros comuns (agente / analista)

1. Contar `chat_messages` sem join na tabela de origem.
2. Usar `consultores_lex` para perguntas sobre consumidor final de energia.
3. Assumir que `clientes_contatos` tem chat (não tem).
4. Tratar `vendas` como métrica de captação Lex sem passar por `users` quando a pergunta é “lead de campanha virou vendedor?”.

---

## Status da documentação

| Domínio | Status |
|---------|--------|
| **Lead Lex** | [SUMARIO.md](../SUMARIO.md) |
| **Lead Cliente** | [fluxo-lp-clientes.md](../cliente/fluxo-lp-clientes.md), [clientes.md](../cliente/clientes.md), [kpis-clientes-dashboard.md](../cliente/kpis-clientes-dashboard.md) |
