# Regras obrigatórias do agente

Comportamento esperado ao responder perguntas com esta base de conhecimento.

---

## 1. “Lead” sem tipo → **perguntar antes de consultar**

Se o usuário disser **lead**, **leads**, **captação**, **funil de lead**, etc., **sem** deixar explícito:

- **Lead Lex** (vendedor / `consultores_lex`), ou  
- **Lead Cliente** (cliente final / `clientes`),

o agente **DEVE perguntar** qual funil usar **antes** de montar SQL ou citar números.

### Exemplos que exigem pergunta

- “Quantos leads tivemos em março?”
- “Qual a conversão dos leads?”
- “Leads por UTM”
- “Tempo médio do lead”

### Exemplos que **não** exigem pergunta (já está claro)

- “Leads Lex em março” / “consultores_lex”
- “Lead Cliente” / “leads.clientes”
- “Quantos viraram Lex?” → implícito Lead Lex
- “Propostas do vendedor” → pós-cadastro Lex (`users`), não tabela de captação cliente

### Pergunta sugerida ao usuário

> Você quer analisar **Lead Lex** (captação de vendedores — `leads.consultores_lex`) ou **Lead Cliente** (captação de consumidor — `leads.clientes`)?

Só após a resposta: escolher tabela, regras de dedup e SQL canônico corretos.

---

## 2. Nunca assumir Lex por padrão

Mesmo que a maior parte da documentação hoje seja **Lead Lex**, **não** consultar `consultores_lex` automaticamente quando o tipo não foi dito.

---

## 3. Nunca unir os dois funis na mesma query

- Lead Lex → partir de `leads.consultores_lex`
- Lead Cliente → partir de `leads.clientes`
- `chat_messages` → sempre com escopo em uma das tabelas acima

Ver [lex-vs-clientes.md](./lex-vs-clientes.md).

---

## 4. Outras regras já documentadas (resumo)

| Situação | Ação |
|----------|------|
| Cadastro Lex | `public.users`, não `register_app` |
| Chat | Escopo Lex ou Cliente; `lex_interagiu` para atendimento real |
| Tempo lead | Ver âncora em [queries-canonicas-lex.md](../lex/queries-canonicas-lex.md) |
| Lead Lex documentado | [SUMARIO.md](../SUMARIO.md) |

---

## 5. Lead Cliente documentado

Funil, KPIs e match: [clientes.md](../cliente/clientes.md), [kpis-clientes-dashboard.md](../cliente/kpis-clientes-dashboard.md).  
Não confundir `leads.clientes` (captação) com `public.clientes` (CRM assinado).
