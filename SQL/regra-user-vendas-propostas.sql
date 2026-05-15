-- =============================================================================
-- Lex cadastrado → propostas → vendas
-- Context: Context/public.users.md, propostas.md, vendas.md
-- =============================================================================

-- Lead → user (após dedup consultores_lex)
-- LEFT JOIN LATERAL (...) u ON true  -- ver regra-lex-join-users.sql

-- User → propostas
-- LEFT JOIN public.propostas p ON p.codigovendedor = u.codigo

-- Proposta → venda
-- LEFT JOIN public.vendas v
--   ON v.codigoproposta = p.codigoproposta
--   AND v.codigovendedor = u.codigo

-- Proposta converteu (flag)
-- p.venda = true

-- Vendas válidas (volume)
-- v.status IS DISTINCT FROM 'CANCELADO'

-- Vendas liberadas (faturando / energia injetando)
-- v.status = 'LIBERADA'

-- Desempenho de lead que virou Lex (exemplo)
/*
SELECT
  cl.id AS lead_id,
  u.codigo AS lex_codigo,
  u.datacadastro,
  COUNT(DISTINCT p.codigoproposta) AS propostas,
  COUNT(DISTINCT p.codigoproposta) FILTER (WHERE p.venda = true) AS propostas_convertidas,
  COUNT(DISTINCT v.codigoproposta) FILTER (
    WHERE v.status IS DISTINCT FROM 'CANCELADO'
  ) AS vendas_nao_canceladas,
  COUNT(DISTINCT v.codigoproposta) FILTER (
    WHERE v.status = 'LIBERADA'
  ) AS vendas_liberadas
FROM leads.consultores_lex cl
-- + dedup + join u
-- LEFT JOIN propostas p ...
-- LEFT JOIN vendas v ...
GROUP BY 1, 2, 3;
*/
