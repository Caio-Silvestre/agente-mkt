-- =============================================================================
-- AUDITORIA — KPI Lex: por que os números podem ter ~dobrado?
-- Período A: junho/2026 (ajuste em cfg se necessário)
--
-- Rode cada bloco no DBeaver. Compare colunas legado vs v2.
-- Doc: Context/auditoria-mudancas-v2.md
-- =============================================================================

WITH cfg AS (
  SELECT
    DATE '2026-06-01' AS start_a,
    DATE '2026-06-30' AS end_a
),

raw AS (
  SELECT cl.*
  FROM leads.consultores_lex cl
  CROSS JOIN cfg
  WHERE cl.created_at::date >= cfg.start_a
    AND cl.created_at::date <= cfg.end_a
),

-- Legado Node-RED: só e-mail, primeiro registro (ASC)
legado_email_asc AS (
  SELECT DISTINCT ON (NULLIF(lower(trim(cl.email)), ''))
    cl.id,
    NULLIF(lower(trim(cl.email)), '') AS k
  FROM raw cl
  WHERE NULLIF(lower(trim(cl.email)), '') IS NOT NULL
  ORDER BY NULLIF(lower(trim(cl.email)), ''), cl.created_at ASC, cl.id ASC
),

-- v2 atual: COALESCE(email, branchio), último registro (DESC)
v2_coalesce_desc AS (
  SELECT DISTINCT ON (
    COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    )
  )
    cl.id,
    COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    ) AS k
  FROM raw cl
  WHERE COALESCE(
    NULLIF(lower(trim(cl.email)), ''),
    NULLIF(trim(cl.branchio_code), '')
  ) IS NOT NULL
  ORDER BY
    COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    ),
    cl.created_at DESC,
    cl.id DESC
),

-- v2 só e-mail DESC (isola efeito do branchio na chave)
v2_email_desc AS (
  SELECT DISTINCT ON (NULLIF(lower(trim(cl.email)), ''))
    cl.id
  FROM raw cl
  WHERE NULLIF(lower(trim(cl.email)), '') IS NOT NULL
  ORDER BY NULLIF(lower(trim(cl.email)), ''), cl.created_at DESC, cl.id DESC
),

-- Mesma pessoa em DUAS chaves: linha com e-mail + linha só branchio (mesmo branchio)
split_identity AS (
  SELECT
    NULLIF(trim(r.branchio_code), '') AS branchio_norm,
    COUNT(*)::int AS linhas_no_periodo,
    COUNT(DISTINCT NULLIF(lower(trim(r.email)), ''))::int AS emails_distintos,
    BOOL_OR(NULLIF(lower(trim(r.email)), '') IS NOT NULL) AS tem_linha_com_email,
    BOOL_OR(NULLIF(lower(trim(r.email)), '') IS NULL AND NULLIF(trim(r.branchio_code), '') IS NOT NULL) AS tem_linha_so_branchio
  FROM raw r
  WHERE NULLIF(trim(r.branchio_code), '') IS NOT NULL
  GROUP BY NULLIF(trim(r.branchio_code), '')
  HAVING COUNT(*) > 1
    AND BOOL_OR(NULLIF(lower(trim(r.email)), '') IS NOT NULL)
    AND BOOL_OR(NULLIF(lower(trim(r.email)), '') IS NULL)
),

cadastro_compare AS (
  SELECT
    b.tipo,
    COUNT(*)::int AS leads_unicos,
    COUNT(*) FILTER (WHERE u.id IS NOT NULL)::int AS cadastro_realizado
  FROM (
    SELECT 'legado_email_asc' AS tipo, x.*
    FROM (
      SELECT DISTINCT ON (NULLIF(lower(trim(cl.email)), '')) cl.*
      FROM raw cl
      WHERE NULLIF(lower(trim(cl.email)), '') IS NOT NULL
      ORDER BY NULLIF(lower(trim(cl.email)), ''), cl.created_at ASC, cl.id ASC
    ) x
    UNION ALL
    SELECT 'v2_coalesce_desc', y.*
    FROM (
      SELECT DISTINCT ON (
        COALESCE(
          NULLIF(lower(trim(cl.email)), ''),
          NULLIF(trim(cl.branchio_code), '')
        )
      ) cl.*
      FROM raw cl
      WHERE COALESCE(
        NULLIF(lower(trim(cl.email)), ''),
        NULLIF(trim(cl.branchio_code), '')
      ) IS NOT NULL
      ORDER BY
        COALESCE(
          NULLIF(lower(trim(cl.email)), ''),
          NULLIF(trim(cl.branchio_code), '')
        ),
        cl.created_at DESC,
        cl.id DESC
    ) y
  ) b
  CROSS JOIN cfg
  LEFT JOIN LATERAL (
    SELECT u.id
    FROM public.users u
    WHERE (
      (b.email IS NOT NULL AND lower(u.email) = lower(b.email))
      OR (
        b.branchio_code IS NOT NULL
        AND u.branchio_code IS NOT NULL
        AND b.branchio_code = u.branchio_code
      )
    )
    AND u.datacadastro::date >= cfg.start_a
    AND u.datacadastro::date <= cfg.end_a
    ORDER BY u.id
    LIMIT 1
  ) u ON true
  GROUP BY b.tipo
)

-- 1) Resumo comparativo de contagens
SELECT '1_resumo_contagens' AS bloco, metrica, valor
FROM (
  SELECT 'totalLeads_bruto' AS metrica, COUNT(*)::int AS valor FROM raw
  UNION ALL SELECT 'legado_leadsUnicos_email_ASC', COUNT(*)::int FROM legado_email_asc
  UNION ALL SELECT 'v2_leadsUnicos_coalesce_DESC', COUNT(*)::int FROM v2_coalesce_desc
  UNION ALL SELECT 'v2_leadsUnicos_so_email_DESC', COUNT(*)::int FROM v2_email_desc
  UNION ALL SELECT 'linhas_so_branchio_sem_email', COUNT(*)::int
    FROM raw r
    WHERE NULLIF(lower(trim(r.email)), '') IS NULL
      AND NULLIF(trim(r.branchio_code), '') IS NOT NULL
  UNION ALL SELECT 'branchio_com_split_email_e_so_branchio', COUNT(*)::int FROM split_identity
) x

UNION ALL

SELECT '2_cadastro', tipo || '.leadsUnicos', leads_unicos::text FROM cadastro_compare
UNION ALL
SELECT '2_cadastro', tipo || '.cadastroRealizado', cadastro_realizado::text FROM cadastro_compare

ORDER BY 1, 2;

-- =============================================================================
-- 3) Amostra: branchios que viram 2 lead_dedup_key (rode separado)
-- =============================================================================
/*
WITH cfg AS (SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a)
SELECT
  r.id,
  r.created_at,
  r.email,
  r.branchio_code,
  COALESCE(NULLIF(lower(trim(r.email)), ''), NULLIF(trim(r.branchio_code), '')) AS lead_dedup_key_v2
FROM leads.consultores_lex r
CROSS JOIN cfg
WHERE r.created_at::date BETWEEN cfg.start_a AND cfg.end_a
  AND NULLIF(trim(r.branchio_code), '') IN (
    SELECT NULLIF(trim(branchio_code), '')
    FROM leads.consultores_lex r2
    CROSS JOIN cfg
    WHERE r2.created_at::date BETWEEN cfg.start_a AND cfg.end_a
      AND NULLIF(trim(r2.branchio_code), '') IS NOT NULL
    GROUP BY NULLIF(trim(r2.branchio_code), '')
    HAVING COUNT(*) > 1
      AND BOOL_OR(NULLIF(lower(trim(r2.email)), '') IS NOT NULL)
      AND BOOL_OR(NULLIF(lower(trim(r2.email)), '') IS NULL)
  )
ORDER BY r.branchio_code, r.created_at;
*/
