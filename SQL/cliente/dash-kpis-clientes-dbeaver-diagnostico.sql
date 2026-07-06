-- =============================================================================
-- DIAGNÓSTICO — Lead Cliente (rode ANTES do KPI no DBeaver)
-- Mostra em quais meses existem leads e quantos há no intervalo testado.
-- =============================================================================

-- 1) Leads por mês (últimos 24 meses) — confira o ANO correto
SELECT
  date_trunc('month', created_at)::date AS mes,
  COUNT(*)::int AS qtd_clientes
FROM leads.clientes
WHERE created_at >= date_trunc('month', CURRENT_DATE) - interval '24 months'
GROUP BY 1
ORDER BY 1 DESC;

-- 2) Contatos exclusivos por mês
SELECT
  date_trunc('month', ct.created_at)::date AS mes,
  COUNT(*)::int AS qtd_contatos
FROM leads.clientes_contatos ct
WHERE NULLIF(LOWER(TRIM(ct.email)), '') IS NOT NULL
  AND ct.created_at >= date_trunc('month', CURRENT_DATE) - interval '24 months'
  AND NOT EXISTS (
    SELECT 1 FROM leads.clientes c2
    WHERE NULLIF(LOWER(TRIM(c2.email)), '') = NULLIF(LOWER(TRIM(ct.email)), '')
  )
GROUP BY 1
ORDER BY 1 DESC;

-- 3) Contagem no intervalo que você vai usar no KPI (AJUSTE AS DATAS)
WITH cfg AS (
  SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a
)
SELECT
  cfg.start_a,
  cfg.end_a,
  current_setting('TIMEZONE') AS session_tz,
  (SELECT COUNT(*) FROM leads.clientes c, cfg
   WHERE c.created_at >= cfg.start_a AND c.created_at < cfg.end_a + interval '1 day') AS clientes_no_periodo,
  (SELECT COUNT(*) FROM leads.clientes_contatos ct, cfg
   WHERE NULLIF(LOWER(TRIM(ct.email)), '') IS NOT NULL
     AND ct.created_at >= cfg.start_a AND ct.created_at < cfg.end_a + interval '1 day'
     AND NOT EXISTS (
       SELECT 1 FROM leads.clientes c2
       WHERE NULLIF(LOWER(TRIM(c2.email)), '') = NULLIF(LOWER(TRIM(ct.email)), '')
     )) AS contatos_no_periodo,
  (SELECT MIN(created_at) FROM leads.clientes) AS min_created_at_geral,
  (SELECT MAX(created_at) FROM leads.clientes) AS max_created_at_geral
FROM cfg;

-- 4) Comparação ::date vs timestamp (se (3) der zero, teste aqui)
WITH cfg AS (
  SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a
)
SELECT
  'created_at::date' AS metodo,
  COUNT(*)::int AS qtd
FROM leads.clientes c, cfg
WHERE c.created_at::date >= cfg.start_a AND c.created_at::date <= cfg.end_a
UNION ALL
SELECT
  'timestamp range' AS metodo,
  COUNT(*)::int
FROM leads.clientes c, cfg
WHERE c.created_at >= cfg.start_a AND c.created_at < cfg.end_a + interval '1 day';
