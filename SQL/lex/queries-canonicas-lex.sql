-- =============================================================================
-- Queries canônicas — Lead Lex (tempo, funil, desempenho)
-- Context: Context/queries-canonicas-lex.md
--
-- Parâmetros: :data_inicio, :data_fim (YYYY-MM-DD) no created_at do LEAD deduplicado
-- Regras: lead_dedup_key, último registro DESC, join users sem filtro de período em u
--         (tempo usa o user encontrado; para KPIs de cadastro no período ver join-users)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- CTE base reutilizável (copiar em qualquer query abaixo)
-- -----------------------------------------------------------------------------
/*
WITH leads_dedup AS (
  SELECT DISTINCT ON (
    COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    )
  )
    cl.id AS lead_id,
    COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    ) AS lead_dedup_key,
    cl.created_at AS lead_created_at,
    cl.email AS lead_email,
    cl.branchio_code,
    cl.utm_source,
    cl.utm_campaign
  FROM leads.consultores_lex cl
  WHERE COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    ) IS NOT NULL
    AND cl.created_at::date >= to_date(:data_inicio, 'YYYY-MM-DD')
    AND cl.created_at::date <= to_date(:data_fim, 'YYYY-MM-DD')
  ORDER BY
    COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    ),
    cl.created_at DESC,
    cl.id DESC
),
leads_com_user AS (
  SELECT
    ld.*,
    u.id AS user_id,
    u.codigo AS user_codigo,
    u.datacadastro AS user_datacadastro
  FROM leads_dedup ld
  LEFT JOIN LATERAL (
    SELECT u.id, u.codigo, u.datacadastro
    FROM public.users u
    WHERE (
      (ld.lead_email IS NOT NULL AND lower(u.email) = lower(ld.lead_email))
      OR (
        ld.branchio_code IS NOT NULL
        AND u.branchio_code IS NOT NULL
        AND ld.branchio_code = u.branchio_code
      )
    )
    ORDER BY u.id
    LIMIT 1
  ) u ON true
)
*/

-- =============================================================================
-- Q1 — Tempo: lead → cadastro (created_at → datacadastro)
-- Pergunta: "Quantos dias do lead até virar Lex?"
-- =============================================================================
/*
WITH leads_dedup AS (...),
leads_com_user AS (...)
SELECT
  ld.lead_id,
  ld.lead_dedup_key,
  ld.lead_created_at,
  u.datacadastro,
  EXTRACT(EPOCH FROM (u.datacadastro - ld.lead_created_at)) / 86400.0 AS dias_lead_ate_cadastro
FROM leads_dedup ld
JOIN leads_com_user lcu ON lcu.lead_id = ld.lead_id
JOIN public.users u ON u.id = lcu.user_id
WHERE u.datacadastro IS NOT NULL
  AND u.datacadastro >= ld.lead_created_at;
*/

-- =============================================================================
-- Q2 — Tempo: cadastro → 1ª proposta (datacadastro → MIN propostas.created_at)
-- Pergunta: "Depois de cadastrar, em quantos dias fez a 1ª proposta?"
-- =============================================================================
/*
WITH leads_dedup AS (...),
leads_com_user AS (...)
SELECT
  lcu.lead_id,
  lcu.user_codigo,
  lcu.user_datacadastro,
  p.primeira_proposta_at,
  EXTRACT(EPOCH FROM (p.primeira_proposta_at - lcu.user_datacadastro)) / 86400.0
    AS dias_cadastro_ate_primeira_proposta
FROM leads_com_user lcu
JOIN LATERAL (
  SELECT MIN(p.created_at) AS primeira_proposta_at
  FROM public.propostas p
  WHERE p.codigovendedor = lcu.user_codigo
    AND p.created_at IS NOT NULL
    AND p.created_at >= lcu.user_datacadastro
) p ON true
WHERE lcu.user_id IS NOT NULL
  AND p.primeira_proposta_at IS NOT NULL;
*/

-- =============================================================================
-- Q3 — Tempo: cadastro → 1ª venda não cancelada
-- Pergunta: "Em quantos dias após cadastro saiu a 1ª venda?"
-- =============================================================================
/*
WITH leads_dedup AS (...),
leads_com_user AS (...)
SELECT
  lcu.lead_id,
  lcu.user_codigo,
  lcu.user_datacadastro,
  v.primeira_venda_at,
  EXTRACT(EPOCH FROM (v.primeira_venda_at - lcu.user_datacadastro)) / 86400.0
    AS dias_cadastro_ate_primeira_venda
FROM leads_com_user lcu
JOIN LATERAL (
  SELECT MIN(v.created_at) AS primeira_venda_at
  FROM public.vendas v
  WHERE v.codigovendedor = lcu.user_codigo
    AND v.created_at IS NOT NULL
    AND v.created_at >= lcu.user_datacadastro
    AND v.status IS DISTINCT FROM 'CANCELADO'
) v ON true
WHERE lcu.user_id IS NOT NULL
  AND v.primeira_venda_at IS NOT NULL;
*/

-- =============================================================================
-- Q4 — Tempo: cadastro → 1ª venda LIBERADA (faturando)
-- Pergunta: "Em quantos dias até a 1ª venda liberada?"
-- =============================================================================
/*
-- Igual Q3, trocar LATERAL por:
-- AND v.status = 'LIBERADA'
*/

-- =============================================================================
-- Q5 — Tempo: lead → 1ª proposta (funil completo desde captação)
-- Pergunta: "Da captação do lead até a 1ª proposta, quantos dias?"
-- Ancora: lead_created_at (não datacadastro)
-- =============================================================================
/*
WITH leads_dedup AS (...),
leads_com_user AS (...)
SELECT
  lcu.lead_id,
  lcu.lead_created_at,
  p.primeira_proposta_at,
  EXTRACT(EPOCH FROM (p.primeira_proposta_at - lcu.lead_created_at)) / 86400.0
    AS dias_lead_ate_primeira_proposta
FROM leads_com_user lcu
JOIN LATERAL (
  SELECT MIN(p.created_at) AS primeira_proposta_at
  FROM public.propostas p
  WHERE p.codigovendedor = lcu.user_codigo
    AND p.created_at IS NOT NULL
    AND p.created_at >= lcu.lead_created_at
) p ON true
WHERE lcu.user_id IS NOT NULL
  AND p.primeira_proposta_at IS NOT NULL;
*/

-- =============================================================================
-- Q6 — Tempo: lead → 1ª venda não cancelada (funil completo)
-- Pergunta: "Da captação até a 1ª venda, quantos dias?"
-- Ancora: lead_created_at
-- =============================================================================
/*
-- Igual Q5 com MIN(vendas.created_at), status não cancelado, >= lead_created_at
*/

-- =============================================================================
-- Q7 — Visão única por lead (todas as latências na mesma linha)
-- Uso: export, cohort, agente responde "tempo do lead X"
-- =============================================================================

WITH leads_dedup AS (
  SELECT DISTINCT ON (
    COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    )
  )
    cl.id AS lead_id,
    COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    ) AS lead_dedup_key,
    cl.created_at AS lead_created_at,
    cl.email AS lead_email,
    cl.branchio_code,
    cl.utm_source,
    cl.utm_campaign
  FROM leads.consultores_lex cl
  WHERE COALESCE(
      NULLIF(lower(trim(cl.email)), ''),
      NULLIF(trim(cl.branchio_code), '')
    ) IS NOT NULL
    AND cl.created_at::date >= to_date(:data_inicio, 'YYYY-MM-DD')
    AND cl.created_at::date <= to_date(:data_fim, 'YYYY-MM-DD')
  ORDER BY 2, cl.created_at DESC, cl.id DESC
),
leads_com_user AS (
  SELECT
    ld.*,
    u.id AS user_id,
    u.codigo AS user_codigo,
    u.datacadastro AS user_datacadastro
  FROM leads_dedup ld
  LEFT JOIN LATERAL (
    SELECT u.id, u.codigo, u.datacadastro
    FROM public.users u
    WHERE (
      (ld.lead_email IS NOT NULL AND lower(u.email) = lower(ld.lead_email))
      OR (
        ld.branchio_code IS NOT NULL
        AND u.branchio_code IS NOT NULL
        AND ld.branchio_code = u.branchio_code
      )
    )
    ORDER BY u.id
    LIMIT 1
  ) u ON true
),
tempos AS (
  SELECT
    lcu.lead_id,
    lcu.lead_dedup_key,
    lcu.lead_created_at,
    lcu.user_datacadastro,
    lcu.user_codigo,
    lcu.utm_campaign,
    p.primeira_proposta_at,
    v.primeira_venda_at,
    vl.primeira_venda_liberada_at
  FROM leads_com_user lcu
  LEFT JOIN LATERAL (
    SELECT MIN(p.created_at) AS primeira_proposta_at
    FROM public.propostas p
    WHERE p.codigovendedor = lcu.user_codigo
      AND p.created_at >= COALESCE(lcu.user_datacadastro, lcu.lead_created_at)
  ) p ON lcu.user_codigo IS NOT NULL
  LEFT JOIN LATERAL (
    SELECT MIN(v.created_at) AS primeira_venda_at
    FROM public.vendas v
    WHERE v.codigovendedor = lcu.user_codigo
      AND v.status IS DISTINCT FROM 'CANCELADO'
      AND v.created_at >= COALESCE(lcu.user_datacadastro, lcu.lead_created_at)
  ) v ON lcu.user_codigo IS NOT NULL
  LEFT JOIN LATERAL (
    SELECT MIN(v.created_at) AS primeira_venda_liberada_at
    FROM public.vendas v
    WHERE v.codigovendedor = lcu.user_codigo
      AND v.status = 'LIBERADA'
      AND v.created_at >= COALESCE(lcu.user_datacadastro, lcu.lead_created_at)
  ) vl ON lcu.user_codigo IS NOT NULL
)
SELECT
  lead_id,
  lead_dedup_key,
  utm_campaign,
  lead_created_at,
  user_datacadastro,
  primeira_proposta_at,
  primeira_venda_at,
  primeira_venda_liberada_at,
  CASE WHEN user_datacadastro IS NOT NULL AND user_datacadastro >= lead_created_at
    THEN ROUND(EXTRACT(EPOCH FROM (user_datacadastro - lead_created_at)) / 86400.0, 2)
  END AS dias_lead_ate_cadastro,
  CASE WHEN user_datacadastro IS NOT NULL AND primeira_proposta_at IS NOT NULL
    THEN ROUND(EXTRACT(EPOCH FROM (primeira_proposta_at - user_datacadastro)) / 86400.0, 2)
  END AS dias_cadastro_ate_primeira_proposta,
  CASE WHEN user_datacadastro IS NOT NULL AND primeira_venda_at IS NOT NULL
    THEN ROUND(EXTRACT(EPOCH FROM (primeira_venda_at - user_datacadastro)) / 86400.0, 2)
  END AS dias_cadastro_ate_primeira_venda,
  CASE WHEN primeira_proposta_at IS NOT NULL
    THEN ROUND(EXTRACT(EPOCH FROM (primeira_proposta_at - lead_created_at)) / 86400.0, 2)
  END AS dias_lead_ate_primeira_proposta,
  CASE WHEN primeira_venda_at IS NOT NULL
    THEN ROUND(EXTRACT(EPOCH FROM (primeira_venda_at - lead_created_at)) / 86400.0, 2)
  END AS dias_lead_ate_primeira_venda,
  CASE WHEN user_datacadastro IS NOT NULL AND primeira_venda_liberada_at IS NOT NULL
    THEN ROUND(EXTRACT(EPOCH FROM (primeira_venda_liberada_at - user_datacadastro)) / 86400.0, 2)
  END AS dias_cadastro_ate_primeira_venda_liberada
FROM tempos
ORDER BY lead_created_at DESC;

-- =============================================================================
-- Q8 — Mediana de tempo por campanha (Growth)
-- Pergunta: "Campanha X: mediana de dias até 1ª venda?"
-- Trocar PERCENTILE_CONT(0.5) e filtrar utm_campaign
-- =============================================================================
/*
SELECT
  utm_campaign,
  COUNT(*) FILTER (WHERE dias_cadastro_ate_primeira_venda IS NOT NULL) AS lex_com_venda,
  PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY dias_cadastro_ate_primeira_venda)
    AS mediana_dias_cadastro_ate_venda
FROM (... Q7 como subquery ...)
WHERE user_datacadastro IS NOT NULL
GROUP BY utm_campaign
ORDER BY mediana_dias_cadastro_ate_venda;
*/
