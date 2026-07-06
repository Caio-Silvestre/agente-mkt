-- =============================================================================
-- AUDITORIA KPI — lexVendendo (Lead Lex)
-- Leads do período cadastrados com venda válida após o lead (sem filtro mês na venda)
-- Âncora: propostas.datavenda >= lead.created_at
-- =============================================================================

WITH cfg AS (
  SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a
),
base AS (
  SELECT DISTINCT ON (
    COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), ''))
  ) cl.*
  FROM leads.consultores_lex cl CROSS JOIN cfg
  WHERE COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), '')) IS NOT NULL
    AND cl.created_at::date BETWEEN cfg.start_a AND cfg.end_a
  ORDER BY COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), '')),
    cl.created_at DESC, cl.id DESC
),
enriched AS (
  SELECT b.id, b.created_at::date AS lead_created_at, u.codigo AS user_codigo, u.id AS user_id
  FROM base b
  LEFT JOIN LATERAL (
    SELECT u.id, u.codigo FROM public.users u
    WHERE (
      (b.email IS NOT NULL AND lower(u.email) = lower(b.email))
      OR (b.branchio_code IS NOT NULL AND u.branchio_code IS NOT NULL AND b.branchio_code = u.branchio_code)
    )
    AND u.datacadastro::date BETWEEN (SELECT start_a FROM cfg) AND (SELECT end_a FROM cfg)
    ORDER BY u.id LIMIT 1
  ) u ON true
)
SELECT 'lexVendendo' AS kpi, COUNT(*)::int AS valor
FROM enriched e
WHERE e.user_id IS NOT NULL
  AND EXISTS (
    SELECT 1
    FROM public.vendas v
    INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
    WHERE v.codigovendedor = e.user_codigo
      AND p.datavenda IS NOT NULL
      AND p.datavenda::date >= e.lead_created_at
      AND v.status NOT ILIKE '%CANCEL%'
  );
