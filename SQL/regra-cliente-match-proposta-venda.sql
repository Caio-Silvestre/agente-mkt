-- =============================================================================
-- Match Lead Cliente → propostas → vendas → public.clientes
-- Context: Context/kpis-clientes-dashboard.md, public.clientes.md
-- =============================================================================

-- PROPOSTA (match_rank menor = melhor)
-- 1: cpf_norm = f_str_numero(p.dados_cliente->>'cpfCnpj')
-- 1: cpf_norm = f_str_numero(p.cliente_complemento->>'cpfCnpj')
-- 2: cep_num_key = p.cep || '#' || p.numero
-- 3: email_norm = lower trim email em JSON dados_cliente / cliente_complemento

-- Proposta canônica por lead_key:
-- ORDER BY (p.venda IS TRUE) DESC, match_rank ASC, p.created_at DESC, proposta_id DESC

-- VENDA
-- 1: cpf_norm = f_str_numero(v.cpfcnpj)
-- 2: via public.clientes.codigoproposta
-- 3: cep+numero via public.clientes → vendas.codigoproposta

-- Flags por lead:
-- tem_venda     : status NOT ILIKE '%CANCEL%'
-- tem_liberada  : status IN ('LIBERADA', 'LIBERADO')
-- tem_cancelada : status ILIKE '%CANCEL%'

-- propostas.venda = true  → proposta converteu; status fino em vendas.status
