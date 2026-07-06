-- =============================================================================
-- AUDITORIA KPI — totalLeads (Lead Lex)
-- Compare com: periodoA.totalLeads no JSON / dash-kpis-lex-dbeaver-resumo.sql
-- Ajuste cfg.start_a / end_a
-- =============================================================================

WITH cfg AS (
  SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a
)
SELECT 'totalLeads' AS kpi, COUNT(*)::int AS valor
FROM leads.consultores_lex cl
CROSS JOIN cfg
WHERE cl.created_at::date >= cfg.start_a
  AND cl.created_at::date <= cfg.end_a;

-- DETALHE (descomente):
/*
WITH cfg AS (SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a)
SELECT cl.id, cl.created_at, cl.email, cl.branchio_code
FROM leads.consultores_lex cl CROSS JOIN cfg
WHERE cl.created_at::date BETWEEN cfg.start_a AND cfg.end_a
ORDER BY cl.created_at DESC;
*/
