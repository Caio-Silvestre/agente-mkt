-- =============================================================================
-- AUDITORIA KPI — total_leads por coorte (Lead Cliente)
-- Antes da dedup canônica — compare com periodoA.self_sale / by_lex
-- Requer: f_str_numero()
-- =============================================================================

WITH cfg AS (
  SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a
),
clientes_emails AS (
  SELECT DISTINCT NULLIF(LOWER(TRIM(email)), '') AS v FROM leads.clientes
  WHERE NULLIF(LOWER(TRIM(email)), '') IS NOT NULL
    AND origem IS DISTINCT FROM 'coonecta'
),
clientes_telefones AS (
  SELECT DISTINCT NULLIF(f_str_numero(telefone), '') AS v FROM leads.clientes
  WHERE NULLIF(f_str_numero(telefone), '') IS NOT NULL
),
leads_base AS (
  SELECT c.created_at, c.ws_channel_id, c.origem
  FROM leads.clientes c CROSS JOIN cfg
  WHERE c.created_at >= cfg.start_a AND c.created_at < cfg.end_a + interval '1 day'
    AND c.origem IS DISTINCT FROM 'coonecta'
  UNION ALL
  SELECT ct.created_at, NULL::text, 'LP'::varchar(250)
  FROM leads.clientes_contatos ct CROSS JOIN cfg
  WHERE ct.created_at >= cfg.start_a AND ct.created_at < cfg.end_a + interval '1 day'
    AND (NULLIF(LOWER(TRIM(ct.email)), '') IS NOT NULL OR NULLIF(f_str_numero(ct.telefone), '') IS NOT NULL)
    AND NOT EXISTS (SELECT 1 FROM clientes_emails e WHERE e.v = NULLIF(LOWER(TRIM(ct.email)), ''))
    AND NOT EXISTS (SELECT 1 FROM clientes_telefones t WHERE t.v = NULLIF(f_str_numero(ct.telefone), ''))
),
leads_coorte AS (
  SELECT CASE WHEN ws_channel_id IS NOT NULL OR COALESCE(origem, 'LP') <> 'LP' THEN 'lex' ELSE 'self_sale' END AS cohorte
  FROM leads_base
)
SELECT 'total_leads' AS kpi, cohorte, COUNT(*)::int AS valor
FROM leads_coorte
GROUP BY cohorte
ORDER BY cohorte;
