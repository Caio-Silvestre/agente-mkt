-- =============================================================================
-- AUDITORIA KPI — leads_unicos por coorte (Lead Cliente)
-- Após dedup COALESCE(email, telefone), só linhas com lead_dedup_key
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
  SELECT
    'cliente:' || c.id::text AS lead_key, c.created_at, c.ws_channel_id, c.origem,
    NULLIF(LOWER(TRIM(c.email)), '') AS email_norm,
    NULLIF(f_str_numero(c.telefone), '') AS telefone_norm
  FROM leads.clientes c CROSS JOIN cfg
  WHERE c.created_at >= cfg.start_a AND c.created_at < cfg.end_a + interval '1 day'
    AND c.origem IS DISTINCT FROM 'coonecta'
  UNION ALL
  SELECT 'contato:' || ct.id::text, ct.created_at, NULL,
    'LP'::varchar(250),
    NULLIF(LOWER(TRIM(ct.email)), ''), NULLIF(f_str_numero(ct.telefone), '')
  FROM leads.clientes_contatos ct CROSS JOIN cfg
  WHERE ct.created_at >= cfg.start_a AND ct.created_at < cfg.end_a + interval '1 day'
    AND (NULLIF(LOWER(TRIM(ct.email)), '') IS NOT NULL OR NULLIF(f_str_numero(ct.telefone), '') IS NOT NULL)
    AND NOT EXISTS (SELECT 1 FROM clientes_emails e WHERE e.v = NULLIF(LOWER(TRIM(ct.email)), ''))
    AND NOT EXISTS (SELECT 1 FROM clientes_telefones t WHERE t.v = NULLIF(f_str_numero(ct.telefone), ''))
),
leads_coorte AS (
  SELECT *,
    CASE WHEN ws_channel_id IS NOT NULL OR COALESCE(origem, 'LP') <> 'LP' THEN 'lex' ELSE 'self_sale' END AS cohorte,
    COALESCE(email_norm, telefone_norm) AS lead_dedup_key
  FROM leads_base
),
leads_canonical AS (
  SELECT DISTINCT ON (lead_dedup_key) *
  FROM leads_coorte
  WHERE lead_dedup_key IS NOT NULL
  ORDER BY lead_dedup_key, created_at DESC, lead_key DESC
)
SELECT 'leads_unicos' AS kpi, cohorte, COUNT(*)::int AS valor
FROM leads_canonical
GROUP BY cohorte
ORDER BY cohorte;
