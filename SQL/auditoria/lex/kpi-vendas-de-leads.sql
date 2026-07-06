-- =============================================================================
-- AUDITORIA KPI — vendasDeLeads (Lead Lex)
-- COUNT(DISTINCT codigoproposta) com datavenda no período
-- Pool leads: captação desde 2025-09-01 até fim do período
-- =============================================================================

WITH cfg AS (
  SELECT
    DATE '2026-06-01' AS start_a,
    DATE '2026-06-30' AS end_a,
    DATE '2025-09-01' AS historico_inicio
),
vendas_periodo AS (
  SELECT v.codigoproposta, v.codigovendedor, p.datavenda AS data_venda_efetiva
  FROM public.vendas v
  INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  CROSS JOIN cfg
  WHERE p.datavenda IS NOT NULL
    AND p.datavenda::date BETWEEN cfg.start_a AND cfg.end_a
    AND v.status NOT ILIKE '%CANCEL%'
),
leads_pool AS (
  SELECT DISTINCT ON (
    COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), ''))
  )
    cl.created_at::date AS lead_created_at,
    COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), '')) AS lead_dedup_key,
    cl.email, cl.branchio_code
  FROM leads.consultores_lex cl
  CROSS JOIN cfg
  WHERE COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), '')) IS NOT NULL
    AND cl.created_at::date >= cfg.historico_inicio
    AND cl.created_at::date <= cfg.end_a
  ORDER BY COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), '')),
    cl.created_at DESC, cl.id DESC
),
pool_enriched AS (
  SELECT lp.*, u.id AS user_id, u.codigo AS user_codigo
  FROM leads_pool lp
  LEFT JOIN LATERAL (
    SELECT u.id, u.codigo FROM public.users u
    WHERE (
      (lp.email IS NOT NULL AND lower(u.email) = lower(lp.email))
      OR (lp.branchio_code IS NOT NULL AND u.branchio_code IS NOT NULL AND lp.branchio_code = u.branchio_code)
    )
    AND u.datacadastro::date >= (SELECT historico_inicio FROM cfg)
    AND u.datacadastro::date <= (SELECT end_a FROM cfg)
    ORDER BY u.id LIMIT 1
  ) u ON true
)
SELECT 'vendasDeLeads' AS kpi, COUNT(DISTINCT vp.codigoproposta)::int AS valor
FROM vendas_periodo vp
INNER JOIN pool_enriched b ON b.user_codigo = vp.codigovendedor
  AND b.user_id IS NOT NULL
  AND vp.data_venda_efetiva::date >= b.lead_created_at;
