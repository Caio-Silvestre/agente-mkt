-- =============================================================================
-- AUDITORIA KPI — cadastroRealizado (Lead Lex)
-- user_id IS NOT NULL; u.datacadastro no período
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
  SELECT b.id AS lead_id, u.id AS user_id
  FROM base b
  LEFT JOIN LATERAL (
    SELECT u.id FROM public.users u
    WHERE (
      (b.email IS NOT NULL AND lower(u.email) = lower(b.email))
      OR (b.branchio_code IS NOT NULL AND u.branchio_code IS NOT NULL AND b.branchio_code = u.branchio_code)
    )
    AND u.datacadastro::date BETWEEN (SELECT start_a FROM cfg) AND (SELECT end_a FROM cfg)
    ORDER BY u.id LIMIT 1
  ) u ON true
)
SELECT 'cadastroRealizado' AS kpi,
  COUNT(*) FILTER (WHERE user_id IS NOT NULL)::int AS valor
FROM enriched;

-- DETALHE:
/*
SELECT lead_id, user_id FROM enriched WHERE user_id IS NOT NULL;
*/
