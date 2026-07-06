# public.users

## Propósito

Usuários do **APP de vendedores (Lex)**. Fonte oficial de **cadastro realizado** após lead em `leads.consultores_lex`.

- **1 lead Lex → no máximo 1 user**
- Se existe user com match, existe `branchio_code` (em geral persistido no cadastro)

## Casamento com lead Lex

| Campo lead | Campo user | Observação |
|------------|------------|------------|
| `lower(email)` | `lower(email)` | Principal quando há e-mail |
| `branchio_code` | `branchio_code` | Deeplink / funil app |
| `phone` / `documento` | *(futuro)* | Não usado nos KPIs atuais |

Ver `SQL/regra-lex-join-users.sql`. Filtro de período em **`datacadastro`** quando o KPI exige cadastro no intervalo.

## Colunas — identidade e operação

| Coluna | Tipo | Descrição |
|--------|------|-----------|
| `id` | serial4 | PK — usado em `chat_messages.id_lex` |
| `email` | text | NOT NULL |
| `name` / `nome` | text | Nome |
| `codigo` | text | **Código Lex** — join com `propostas` e `vendas` |
| `phone` | varchar | Telefone |
| `documento` | varchar | CPF/CNPJ do vendedor |
| `datacadastro` | timestamp | Data de cadastro no app |
| `branchio_code` | varchar(255) | Link com lead / Branch |
| `canceled` | bool | Usuário cancelado |
| `liberado` | bool | Default `true` |
| `passwd` | text | **Não usar em analytics** |

## Hierarquia e programa

| Coluna | Descrição |
|--------|-----------|
| `superior_imediato` | Código do gestor Lex; `Lex00000` = sem gestor atribuído (KPI *Lex atribuídos ao gestor*) |
| `partnercode` | Código parceiro |
| `nivel` / `novo_nivel` | Nível (default nível `White`) |
| `cargo` | Default `Consultor` |

## Endereço e geo

`cep`, `rua`, `numero`, `bairro`, `complemento`, `cidade`, `uf`, `latitude`, `longitude`, `geo_ref`

## App, onboarding e flags

| Coluna | Descrição |
|--------|-----------|
| `tutorial_concluido` | Tutorial |
| `onboarding_concluido` | Onboarding |
| `login_social` / `social_provider` / `social_sub` | Login social |
| `deviceid` / `deviceinfo` / `session` / `pushtoken` | Dispositivo e push |
| `aceite_termos` | Termos aceitos |
| `pro` / `pro_date` / `pro_pg` / `pro_pg_type` | Plano Pro |
| `lexc` / `lexc_pago` / `lexc_pago_date` / `vme_lexc` | Programa LexC |

## Recebimento de leads (distribuição)

| Coluna | Default |
|--------|---------|
| `receive_lead` | true |
| `receive_lead_lex` | false |
| `receive_remkt_lead_lex` | false |
| `receive_lead_clientes` | false |
| `receive_remkt_lead_clientes` | false |

## Métricas internas (VME / contadores)

Campos acumulados no perfil do vendedor — usar com critério; para KPIs de marketing preferir **`vendas`** / **`propostas`**:

`vme_indicacoes`, `vme_vendas`, `vme_vendas_retido`, `vme_vendas_liberado`, `vme_mensalidades`, `vme_vendas_cancelado`, `vme_faturas_pagas`, `vme_recorrencias`, `indicacoes`, `vendas`, `mensalidades`, `recorrencias`, `target_sum`, `risco_anomalo`, `elegibilidade_base`, etc.

## Relacionamentos

| Tabela | Join |
|--------|------|
| `leads.consultores_lex` | email, `branchio_code` |
| `public.propostas` | `users.codigo = propostas.codigovendedor` |
| `public.vendas` | `users.codigo = vendas.codigovendedor` |
| `leads.chat_messages` | `users.id = chat_messages.id_lex` |

## SQL relacionado

- `SQL/regra-lex-join-users.sql`
- `SQL/regra-user-vendas-propostas.sql`

## Notas

- **Cadastro oficial** de lead Lex = linha nesta tabela após match.
- `documento` pode servir match futuro com lead; hoje KPIs usam e-mail + `branchio_code`.
