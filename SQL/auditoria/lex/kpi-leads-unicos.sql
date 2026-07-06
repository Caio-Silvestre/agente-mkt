-- =============================================================================
-- AUDITORIA KPI — leadsUnicos (Lead Lex)
-- Dedup: COALESCE(email, branchio_code), último registro DESC
-- =============================================================================

WITH cfg AS (
  SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a
),
base AS (
  SELECT DISTINCT ON (
    COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    )
  ) cl.*
  FROM leads.consultores_lex cl
  CROSS JOIN cfg
  WHERE COALESCE(
    NULLIF(lower(trim(cl.email)), ''),
    NULLIF(trim(cl.branchio_code), '')
  ) IS NOT NULL
    AND cl.created_at::date >= cfg.start_a
    AND cl.created_at::date <= cfg.end_a
  ORDER BY
    COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    ),
    cl.created_at DESC,
    cl.id DESC
)
SELECT 'leadsUnicos' AS kpi, COUNT(*)::int AS valor FROM base;

-- DETALHE:
/*
WITH cfg AS (SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a),
base AS ( ... mesmo CTE base acima ... )
SELECT id, created_at, email, branchio_code,
  COALESCE(NULLIF(lower(trim(email)), ''), NULLIF(trim(branchio_code), '')) AS lead_dedup_key
FROM base ORDER BY created_at DESC;
*/
