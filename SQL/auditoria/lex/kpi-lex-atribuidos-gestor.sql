-- =============================================================================
-- AUDITORIA KPI — lexAtribuidosGestor (Lead Lex)
-- Cadastrado + COALESCE(superior_imediato, 'Lex00000') <> 'Lex00000'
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
  SELECT u.id AS user_id, u.superior_imediato
  FROM base b
  LEFT JOIN LATERAL (
    SELECT u.id, u.superior_imediato FROM public.users u
    WHERE (
      (b.email IS NOT NULL AND lower(u.email) = lower(b.email))
      OR (b.branchio_code IS NOT NULL AND u.branchio_code IS NOT NULL AND b.branchio_code = u.branchio_code)
    )
    AND u.datacadastro::date BETWEEN (SELECT start_a FROM cfg) AND (SELECT end_a FROM cfg)
    ORDER BY u.id LIMIT 1
  ) u ON true
)
SELECT 'lexAtribuidosGestor' AS kpi,
  COUNT(*) FILTER (
    WHERE user_id IS NOT NULL
      AND COALESCE(superior_imediato, 'Lex00000') <> 'Lex00000'
  )::int AS valor
FROM enriched;
