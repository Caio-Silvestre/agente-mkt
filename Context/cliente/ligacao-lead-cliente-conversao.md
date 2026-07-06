# Ligação Lead Cliente → conversão (proposta / venda)

Guia de como o dashboard e a lista **ligam captação MKT** a **proposta**, **venda** e **cliente assinado** no CRM.

**Implementação:** `NodeRED/cliente/lib/buildClienteMatchSql.js` (KPI + lista)  
**SQL:** `SQL/cliente/regra-cliente-match-proposta-venda.sql`  
**Teste DBeaver:** `SQL/cliente/dash-kpis-clientes-dbeaver.sql`, `SQL/cliente/lista-lead-clientes-dbeaver-tabela.sql`

---

## 1. Três “mundos” de cliente (não misturar)

| Tabela                        | Papel                                   | Quando existe                                          |
| ----------------------------- | --------------------------------------- | ------------------------------------------------------ |
| **`leads.clientes`**          | Lead de captação (LP)                   | Pessoa preencheu form de energia solar                 |
| **`leads.clientes_contatos`** | Pré-form self sale (só e-mail/celular)  | Antes do form completo em `leads.clientes`             |
| **`public.clientes`**         | Cliente **assinado** no CRM operacional | Após fechamento / assinatura na base                   |
| **`public.propostas`**        | Proposta comercial gerada no app        | Lex monta proposta para o consumidor                   |
| **`public.vendas`**           | Venda fechada (status operacional)      | Proposta que virou contrato; status em `vendas.status` |

**Regra de ouro:** métricas de **conversão de campanha** partem de **`leads.clientes` ∪ contatos exclusivos**, nunca só de `public.clientes`.  
`public.clientes` entra como **ponte** (`codigoproposta`) para achar a venda, não como definição de “lead”.

Ver também: [clientes.md](./clientes.md), [public.clientes.md](./public.clientes.md), [lex-vs-clientes.md](../compartilhado/lex-vs-clientes.md).

---

## 2. Funil completo (visão de negócio)

```text
LP (coorte lex ou self_sale)
  │
  ├─ leads.clientes_contatos  (opcional — self sale, só e-mail ainda não em clientes)
  │
  └─ leads.clientes           (captação — âncora de MKT)
        │
        ├─ [chat] leads.chat_messages  (só coorte lex, ws_channel_id)
        │
        ├─ MATCH ──► public.propostas
        │
        ├─ MATCH ──► public.clientes  (CRM assinado — ponte codigoproposta)
        │
        └─ MATCH ──► public.vendas   (status LIBERADA, cancelada, etc.)
```

**Coortes** (após unificar a base):

| `cohorte`   | Condição |
| ----------- | -------- |
| `lex`       | `ws_channel_id IS NOT NULL` **ou** `origem <> 'LP'` |
| `self_sale` | `ws_channel_id IS NULL` **e** `origem = 'LP'` |

Fluxo LP: [fluxo-lp-clientes.md](./fluxo-lp-clientes.md).

---

## 3. Pipeline SQL (ordem das CTEs)

Toda query de KPI ou lista segue esta sequência:

```text
1. leads_base_*          clientes ∪ contatos_exclusivos (filtro período no created_at)
2. leads_coorte_*        atribui lex | self_sale
3. leads_canonical_*     dedup lead_dedup_key (email ou telefone)
4. propostas_match_*     candidatos lead → proposta
5. propostas_validas_*   filtro temporal + período
6. propostas_por_lead_*  contagem por lead
7. public_clientes_candidatos_*   lead → public.clientes
8. vendas_candidatos_*   lead → vendas (3 caminhos)
9. vendas_validas_*      datavenda + regras de período
10. venda_canonica_*     uma venda “oficial” por lead (lista)
11. vendas_flags_*       tem_venda / tem_liberada / tem_cancelada (KPI)
```

A partir do passo **3**, toda conversão usa **`leads_canonical_*`** (um lead lógico por e-mail).

---

## 4. Base unificada de leads

### 4.1 `leads.clientes`

Registro principal da LP (nome, e-mail, CPF, CEP, número, UTMs, `ws_channel_id`).

### 4.2 `leads.clientes_contatos` (exclusivos)

Entra na base **somente** se:

- tem `email_norm` válido, e
- **não** existe linha em `leads.clientes` com o mesmo e-mail.

Representa self sale que parou no pré-form.

### 4.3 Chave estável por linha

```text
lead_key = 'cliente:' || id   ou   'contato:' || id
```

### 4.4 Deduplicação (`leads_canonical`)

| Situação                  | Regra                                                                                   |
| ------------------------- | --------------------------------------------------------------------------------------- |
| Chave                     | `lead_dedup_key = COALESCE(email_norm, telefone_norm)`                                  |
| `telefone_norm`           | `NULLIF(f_str_numero(telefone), '')` — só dígitos                                       |
| Com chave                 | `DISTINCT ON (lead_dedup_key)` — fica o **último** (`created_at DESC`, `lead_key DESC`) |
| Sem e-mail e sem telefone | mantém **todas** as linhas                                                              |

**Prioridade na chave:** se o lead tem e-mail, dedup por e-mail; senão, por telefone (mesmo padrão do `lead_dedup_key` do Lex com e-mail/branchio).

Contatos exclusivos entram com **e-mail ou telefone** e são excluídos se já existir em `leads.clientes` com o mesmo e-mail **ou** o mesmo telefone normalizado.

---

## 5. Chaves normalizadas (match)

Calculadas na base do lead (e espelhadas na proposta / CRM):

| Chave         | Expressão                                   | Uso                  |
| ------------- | ------------------------------------------- | -------------------- |
| `email_norm`  | `NULLIF(lower(trim(email)), '')`            | Dedup e match rank 3 |
| `cpf_norm`    | `NULLIF(f_str_numero(cpfcnpj), '')`         | Match rank 1         |
| `cep_num_key` | `cep \|\| '#' \|\| numero` (ambos NOT NULL) | Match rank 2         |

Função **`f_str_numero`** — remove máscara de CPF/CNPJ para comparação.

Contatos exclusivos costumam ter só `email_norm`; CPF e CEP ficam NULL até virarem `leads.clientes`.

---

## 6. Prioridade de match (`match_rank`)

**Menor rank = match mais confiável.** Mesma ordem para proposta, `public.clientes` e venda.

| Rank  | Critério     | Lead          | Destino                        |
| ----- | ------------ | ------------- | ------------------------------ |
| **1** | CPF/CNPJ     | `cpf_norm`    | `f_str_numero(...)` no destino |
| **2** | CEP + número | `cep_num_key` | `cep \|\| '#' \|\| numero`     |
| **3** | E-mail       | `email_norm`  | `lower(trim(email))`           |

### 6.1 Proposta (`public.propostas`)

CPF pode vir de:

- `dados_cliente->>'cpfCnpj'`
- `cliente_complemento->>'cpfCnpj'`

E-mail pode vir de:

- `dados_cliente->>'email'` / `'Email'`
- `cliente_complemento->>'email'`

CEP+número: colunas `propostas.cep` e `propostas.numero`.

### 6.2 Cliente CRM (`public.clientes`)

Mesma hierarquia: CPF → `cep_num_key` → e-mail em `public.clientes.email`.

Uso principal: obter **`codigoproposta`** para ligar à venda.

### 6.3 Desempate quando há vários candidatos

| Etapa                                 | Ordem de preferência                                          |
| ------------------------------------- | ------------------------------------------------------------- |
| **Venda canônica** (lista / exibição) | `LIBERADA`/`LIBERADO` → menor `match_rank` → `datavenda` DESC |
| **Par lead+proposta**                 | menor `match_rank` na dupla `(lead_key, proposta_id)`         |
| **Flags KPI**                         | `BOOL_OR` em **todas** as vendas válidas do lead no período   |

---

## 7. Ligação Lead → Proposta

```text
leads_canonical
    │
    ├─ rank 1: cpf_norm = f_str_numero(propostas JSON cpfCnpj)
    ├─ rank 2: cep_num_key = propostas.cep || '#' || propostas.numero
    └─ rank 3: email_norm = email no JSON da proposta
```

### Filtros temporais (conversão do período)

Uma proposta só conta se:

1. **`p.created_at >= lead.created_at`** — proposta não pode ser “anterior” ao lead;
2. **`p.created_at` dentro do período** do dashboard (ex.: junho).

**KPI `propostas_geradas`:** lead canônico com `total_propostas > 0` após esses filtros.

---

## 8. Ligação Lead → `public.clientes` → Venda

`public.clientes` **não** substitui o lead; é ponte para `codigoproposta`:

```text
leads_canonical
    │
    ├─ rank 1: cpf_norm = f_str_numero(public.clientes.cpfcnpj)
    ├─ rank 2: cep_num_key = public.clientes.cep#numero
    └─ rank 3: email_norm = public.clientes.email
            │
            └──► public.clientes.codigoproposta
                        │
                        └──► public.vendas.codigoproposta
```

---

## 9. Ligação Lead → Venda (três caminhos)

Além da ponte via `public.clientes`, a venda pode ser encontrada **diretamente**:

| Caminho | Como                                                             | `match_rank` |
| ------- | ---------------------------------------------------------------- | ------------ |
| **A**   | `cpf_norm` do lead = `f_str_numero(vendas.cpfcnpj)`              | 1            |
| **B**   | `public.clientes` (match acima) → `vendas.codigoproposta`        | rank do PC   |
| **C**   | CEP+número do lead = `public.clientes` → `vendas.codigoproposta` | 2            |

Em todos os caminhos, busca-se **`propostas.datavenda`** pelo `codigoproposta` (LEFT JOIN).  
**Sem `datavenda` preenchido, a venda não entra nas métricas de conversão v2.**

### Filtros temporais (venda)

Uma venda candidata vira **venda válida** se:

1. **`datavenda IS NOT NULL`**
2. **`datavenda::date >= lead.created_at::date`** — venda no mesmo dia do lead ou depois
3. **`datavenda` dentro do período** — conversão atribuída ao mês da campanha (ex.: lead e venda em junho)

> Âncora oficial: **`propostas.datavenda`**, não `vendas.created_at`.

### Status agregados por lead (`vendas_flags`)

| Flag            | Definição                                                                 |
| --------------- | ------------------------------------------------------------------------- |
| `tem_venda`     | alguma venda válida com status **não** cancelado (`NOT ILIKE '%CANCEL%'`) |
| `tem_liberada`  | alguma com `LIBERADA` ou `LIBERADO`                                       |
| `tem_cancelada` | alguma com status contendo `CANCEL`                                       |

KPI conta **leads** com a flag verdadeira (não conta vendas duplicadas por lead canônico).

### Venda canônica (lista)

Para **exibir** uma linha por lead na lista:

```sql
ORDER BY
  lead_key,
  CASE WHEN status IN ('LIBERADA','LIBERADO') THEN 0 ELSE 1 END,
  match_rank ASC,
  data_venda_efetiva DESC,
  codigoproposta DESC
```

Filtro comum na lista: `status_venda IN ('LIBERADO', 'LIBERADA')`.

---

## 10. Diagrama da ligação (conversão)

```mermaid
flowchart LR
  subgraph captacao [Captação MKT]
    CT[leads.clientes_contatos]
    LC[leads.clientes]
    CT -->|email exclusivo| BASE[leads_base]
    LC --> BASE
    BASE --> DEDUP[leads_canonical]
  end

  subgraph match [Match rank 1 CPF 2 CEP 3 email]
    DEDUP --> P[public.propostas]
    DEDUP --> PC[public.clientes]
    PC --> V[public.vendas]
    DEDUP -->|CPF direto| V
  end

  subgraph tempo [Filtros temporais]
    P -->|created_at >= lead e no período| KPI_P[propostas_geradas]
    V -->|datavenda >= lead e no período| KPI_V[vendas_liberadas]
  end
```

---

## 11. Como cada KPI usa a ligação

| KPI                 | Ligação resumida                                                   |
| ------------------- | ------------------------------------------------------------------ |
| `total_leads`       | Contagem **antes** da dedup, por coorte                            |
| `leads_unicos`      | Canônicos com `email_norm`                                         |
| `propostas_geradas` | `leads_canonical` ⋈ `propostas_por_lead` com `total_propostas > 0` |
| `vendas_realizadas` | `leads_canonical` ⋈ `vendas_flags` com `tem_venda`                 |
| `vendas_liberadas`  | idem com `tem_liberada`                                            |
| `vendas_canceladas` | idem com `tem_cancelada`                                           |

**Total liberadas no período** = `self_sale.vendas_liberadas` + `by_lex.vendas_liberadas`.

Lista com `status_venda = LIBERADO/LIBERADA` deve alinhar com essa soma (mesmo período e mesmas datas).

---

## 12. Erros comuns (evitar)

| Erro                                                          | Por quê está errado                                                     |
| ------------------------------------------------------------- | ----------------------------------------------------------------------- |
| Contar `public.clientes` como “leads da campanha”             | CRM assinado ≠ captação LP                                              |
| Usar `leads.clientes` e `public.clientes` como a mesma tabela | Schemas e momentos do funil diferentes                                  |
| Match só por e-mail quando lead tem CPF                       | CPF tem rank 1 — e-mail é fallback                                      |
| `vendas.created_at` no período em vez de `datavenda`          | v2 exige `propostas.datavenda`                                          |
| Venda antes do lead (`datavenda < lead.created_at`)           | excluída — não é conversão desse lead                                   |
| Lista sem dedup, KPI com dedup                                | mesma pessoa duas vezes na lista                                        |
| Confundir Lead Lex (`consultores_lex`) com Lead Cliente       | funis separados — [regras-agente.md](../compartilhado/regras-agente.md) |

---

## 13. Onde testar e auditar

| Objetivo                        | Arquivo                                                                          |
| ------------------------------- | -------------------------------------------------------------------------------- |
| KPI JSON completo               | `SQL/cliente/dash-kpis-clientes-dbeaver.sql`                                     |
| KPI tabela resumo               | `SQL/cliente/dash-kpis-clientes-dbeaver-resumo.sql`                              |
| Linhas com venda LIBERADA       | `SQL/auditoria/cliente/dash-kpis-clientes-dbeaver-auditoria.sql`                 |
| Diagnóstico (mês/ano dos leads) | `SQL/cliente/dash-kpis-clientes-dbeaver-diagnostico.sql`                         |
| Lista LIBERADO/LIBERADA         | `SQL/cliente/lista-lead-clientes-dbeaver-tabela.sql`                             |
| Node-RED produção               | `NodeRED/cliente/kpi-lead-clientes.js`, `NodeRED/cliente/lista-lead-clientes.js` |

---

## 14. Referências cruzadas

- KPIs e parâmetros: [kpis-clientes-dashboard.md](./kpis-clientes-dashboard.md)
- Funil pós-captação: [desempenho-lead-cliente.md](./desempenho-lead-cliente.md)
- Propostas: [propostas.md](../compartilhado/propostas.md)
- Vendas e status: [vendas.md](../compartilhado/vendas.md)
- Unificação base: `SQL/cliente/regra-cliente-lead-unificacao.sql`
