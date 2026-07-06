# Auditoria — mudanças v2 e números que “dobraram”

Guia para revisar com calma **Lead Lex** e **Lead Cliente** após migração v2.

**SQL Lex (junho/2026):** `SQL/auditoria/lex/dash-kpis-lex-dbeaver-auditoria.sql`

---

## 1. Primeiro passo: qual KPI dobrou?

| Se dobrou…                                                   | Provável causa                                                       | O que rodar                     |
| ------------------------------------------------------------ | -------------------------------------------------------------------- | ------------------------------- |
| **só `leadsUnicos`** (totalLeads igual)                      | Nova chave de dedup ou identidade partida                            | Auditoria Lex §2                |
| **`cadastroRealizado` / `baixaramApp`** (leadsUnicos ~igual) | Dedup ASC→DESC escolhe outro registro                                | Auditoria Lex §3                |
| **`totalLeads`**                                             | Não é dedup — período errado ou query duplicada                      | Conferir filtro de datas        |
| **`atendido` / chat**                                        | Nova base (branchio + `lead_dedup_key`) ou definição `lex_interagiu` | Auditoria Lex §4                |
| **`vendasDeLeads` / `lexVendendo`**                          | `datavenda` vs `created_at`                                          | Comparar com legado + propostas |
| **Clientes `leads_unicos`**                                  | Telefone entrou na dedup + contatos exclusivos                       | Auditoria Cliente §5            |

---

## 2. Lead Lex — mudanças que **aumentam** contagem

### 2.1 `lead_dedup_key` inclui `branchio_code` (legado: só e-mail)

**Antes:** leads sem e-mail **não entravam** em `leadsUnicos`.

**Agora:** deeplink só com `branchio_code` entra.

**Efeito:** sobe `leadsUnicos` — proporcional à quantidade de linhas só-branchio no período.

### 2.2 Identidade partida (causa forte de ~2×)

Documentação diz que o funil **atualiza a mesma linha** via `branchio_code`, mas na prática podem existir:

- Linha A: já tem **e-mail** (chave = e-mail)
- Linha B: mesmo `branchio_code`, **sem e-mail** (chave = branchio)

`COALESCE(email, branchio)` trata como **dois leads** → ~dobra para esses casos.

**Diagnóstico:** query `branchio_com_split_email_e_so_branchio` em `dash-kpis-lex-dbeaver-auditoria.sql`.

**Correção possível (fase 2):** dedup em dois passos — propagar e-mail para linhas do mesmo `branchio_code` antes do `DISTINCT ON`, ou chave canônica por grafo email↔branchio.

### 2.3 Dedup ASC → DESC (primeiro vs último registro)

**Não muda** o número de `leadsUnicos` (ainda 1 por chave).

**Muda** cadastro, download e vendas: o **último** registro do período costuma estar mais maduro (já baixou app / cadastrou).

**Efeito:** `cadastroRealizado`, `baixaramApp`, `lexVendendo` podem **subir forte** sem `leadsUnicos` subir.

### 2.4 Variante A — filtro `u.datacadastro` no período

Mantida de propósito. Não infla sozinha; alinha `cadastrou` (chat) com `cadastroRealizado`.

### 2.5 Vendas — `propostas.datavenda`

Pode **subir ou cair** vs `vendas.created_at`; raramente dobra todos os KPIs de lead.

---

## 3. Lead Lex — mudanças que **reduzem** contagem

| Mudança                           | KPI afetado                           |
| --------------------------------- | ------------------------------------- |
| `lex_interagiu` (não só `id_lex`) | `atendido`, `atendidoCadastrou`       |
| `lead_falou` com 4 msgs sistema   | `onlyCode`                            |
| Escopo chat só `consultores_lex`  | `semAtendimento` / `emAtendimento` RT |

Se **atendimento** caiu mas **funil** subiu, são efeitos diferentes.

---

## 4. Lead Cliente — mudanças relevantes

| Mudança                                       | Efeito                           |
| --------------------------------------------- | -------------------------------- |
| Dedup `COALESCE(email, telefone)`             | `leads_unicos` sobe vs só e-mail |
| Contatos exclusivos por e-mail **e** telefone | mais linhas em `total_leads`     |
| `datavenda` no período                        | vendas / funil baseGeral         |
| Funil pizzas em `leads_canonical`             | UTMs podem mudar vs só e-mail    |

---

## 5. Checklist de revisão (ordem sugerida)

1. Rodar `SQL/dash-kpis-lex-dbeaver-auditoria.sql` (junho/2026).
2. Anotar: `totalLeads_bruto`, `legado_leadsUnicos`, `v2_leadsUnicos`, `linhas_so_branchio`, `branchio_com_split`.
3. Se `v2 - legado ≈ linhas_so_branchio + split` → confirmar causa §2.1 e §2.2.
4. Comparar `2_cadastro_por_tipo` (ASC vs DESC).
5. Só então decidir: aceitar nova regra, ajustar dedup, ou híbrido (e-mail only para dashboard até corrigir identidade).

---

## 6. Decisões pendentes (produto)

1. **Leads só branchio** entram em `leadsUnicos`? (doc diz sim; legado diz não.)
2. **Mesmo branchio em 2 linhas** (com/sem e-mail) = 1 ou 2 leads?
3. **Dedup DESC** é regra final para cadastro no período?
4. Clientes: telefone na dedup — manter?

---

## 7. Arquivos da migração

| Funil         | Script                                                                      | DBeaver                                             |
| ------------- | --------------------------------------------------------------------------- | --------------------------------------------------- |
| Lex KPI       | `NodeRED/lex/experimental/kpi-lead-lex.js`                                  | `SQL/lex/dash-kpis-lex-dbeaver.sql`                 |
| Cliente KPI   | `NodeRED/cliente/kpi-lead-clientes.js`                                      | `SQL/cliente/dash-kpis-clientes-dbeaver-resumo.sql` |
| Cliente funil | `NodeRED/cliente/funil-pizza-lead-clientes.js`                              | —                                                   |
| Match         | `Context/lex/match-kpis-lex.txt`, `Context/cliente/match-kpis-clientes.txt` | —                                                   |
