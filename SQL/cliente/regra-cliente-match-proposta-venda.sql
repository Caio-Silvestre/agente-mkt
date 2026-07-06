-- =============================================================================
-- Match Lead Cliente → propostas → vendas → public.clientes (v2)
-- Context: Context/kpis-clientes-dashboard.md, Context/ligacao-lead-cliente-conversao.md
-- Implementação: NodeRED/lib/buildClienteMatchSql.js
-- =============================================================================

-- ORDEM DE MATCH (match_rank menor = melhor) — propostas, public.clientes, vendas
-- 1: cpf_norm = f_str_numero(...)
-- 2: cep_num_key = cep || '#' || numero
-- 3: email_norm (lower trim)

-- PROPOSTA
-- Filtros:
--   p.created_at >= lead.created_at
--   p.created_at no período (KPI propostas_geradas / lista)
-- Dedup par lead+proposta: menor match_rank

-- VENDA
-- Âncora temporal: propostas.datavenda (obrigatório — vendas sem datavenda não entram)
-- Filtros:
--   datavenda::date >= lead.created_at::date  (mesmo dia permitido)
--   datavenda no período (conversão do período)
-- Caminhos:
--   1 CPF lead → vendas.cpfcnpj (+ join propostas p/ datavenda)
--   2 public.clientes (CPF/CEP/email) → vendas.codigoproposta
--   3 CEP+numero lead → public.clientes → vendas
-- Venda canônica (exibição): LIBERADA/LIBERADO > match_rank > datavenda DESC
-- Flags KPI (agregação): BOOL_OR em vendas_validas por lead_key
--   tem_venda     : status NOT ILIKE '%CANCEL%'
--   tem_liberada  : status IN ('LIBERADA', 'LIBERADO')
--   tem_cancelada : status ILIKE '%CANCEL%'

-- DEDUP LEAD
-- lead_dedup_key = COALESCE(email_norm, telefone_norm)
-- DISTINCT ON (lead_dedup_key) ORDER BY created_at DESC, lead_key DESC
-- Sem lead_dedup_key: mantém todas as linhas

-- CHAT (KPI atendimento)
-- lex_interagiu: id_lex + (content fora sistema OU attachment)
-- RT: canais ⊆ leads.clientes.ws_channel_id
