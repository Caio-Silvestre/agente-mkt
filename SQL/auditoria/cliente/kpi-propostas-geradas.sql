-- =============================================================================
-- AUDITORIA KPI — propostas_geradas por coorte (Lead Cliente)
-- Leads canônicos com total_propostas > 0 no período
-- =============================================================================

-- Espelha coluna propostas_geradas de dash-kpis-clientes-dbeaver-resumo.sql

WITH cfg AS (SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a),
clientes_emails AS (
  SELECT DISTINCT NULLIF(LOWER(TRIM(email)), '') AS v FROM leads.clientes WHERE NULLIF(LOWER(TRIM(email)), '') IS NOT NULL
    AND origem IS DISTINCT FROM 'coonecta'
),
clientes_telefones AS (
  SELECT DISTINCT NULLIF(f_str_numero(telefone), '') AS v FROM leads.clientes WHERE NULLIF(f_str_numero(telefone), '') IS NOT NULL
),
leads_base AS (
  SELECT 'cliente:' || c.id::text AS lead_key, c.created_at, c.ws_channel_id, c.origem,
    NULLIF(LOWER(TRIM(c.email)), '') AS email_norm, NULLIF(f_str_numero(c.telefone), '') AS telefone_norm,
    NULLIF(f_str_numero(c.cpfcnpj), '') AS cpf_norm,
    CASE WHEN c.cep IS NOT NULL AND c.numero IS NOT NULL THEN c.cep::text || '#' || c.numero::text END AS cep_num_key
  FROM leads.clientes c CROSS JOIN cfg
  WHERE c.created_at >= cfg.start_a AND c.created_at < cfg.end_a + interval '1 day'
    AND c.origem IS DISTINCT FROM 'coonecta'
  UNION ALL
  SELECT 'contato:' || ct.id::text, ct.created_at, NULL,
    'LP'::varchar(250),
    NULLIF(LOWER(TRIM(ct.email)), ''), NULLIF(f_str_numero(ct.telefone), ''),
    NULL::text, NULL::text
  FROM leads.clientes_contatos ct CROSS JOIN cfg
  WHERE ct.created_at >= cfg.start_a AND ct.created_at < cfg.end_a + interval '1 day'
    AND (NULLIF(LOWER(TRIM(ct.email)), '') IS NOT NULL OR NULLIF(f_str_numero(ct.telefone), '') IS NOT NULL)
    AND NOT EXISTS (SELECT 1 FROM clientes_emails e WHERE e.v = NULLIF(LOWER(TRIM(ct.email)), ''))
    AND NOT EXISTS (SELECT 1 FROM clientes_telefones t WHERE t.v = NULLIF(f_str_numero(ct.telefone), ''))
),
leads_coorte AS (
  SELECT *, CASE WHEN ws_channel_id IS NOT NULL OR COALESCE(origem, 'LP') <> 'LP' THEN 'lex' ELSE 'self_sale' END AS cohorte,
    COALESCE(email_norm, telefone_norm) AS lead_dedup_key FROM leads_base
),
leads_canonical AS (
  SELECT DISTINCT ON (lead_dedup_key) * FROM leads_coorte WHERE lead_dedup_key IS NOT NULL
  ORDER BY lead_dedup_key, created_at DESC, lead_key DESC
  UNION ALL SELECT * FROM leads_coorte WHERE lead_dedup_key IS NULL
),
propostas_periodo AS (
  SELECT p.id, p.created_at,
    NULLIF(f_str_numero(p.dados_cliente->>'cpfCnpj'), '') AS cpf_dc,
    NULLIF(f_str_numero(p.cliente_complemento->>'cpfCnpj'), '') AS cpf_cc,
    CASE WHEN p.cep IS NOT NULL AND p.numero IS NOT NULL THEN p.cep::text || '#' || p.numero::text END AS cep_num_key,
    NULLIF(LOWER(TRIM(COALESCE(p.dados_cliente->>'email', p.dados_cliente->>'Email', p.cliente_complemento->>'email'))), '') AS email_norm
  FROM public.propostas p CROSS JOIN cfg
  WHERE p.created_at::date BETWEEN cfg.start_a AND cfg.end_a
),
propostas_match AS (
  SELECT l.lead_key, pp.id AS proposta_id FROM leads_canonical l
  INNER JOIN propostas_periodo pp ON l.cpf_norm IS NOT NULL AND l.cpf_norm IN (pp.cpf_dc, pp.cpf_cc)
  UNION SELECT l.lead_key, pp.id FROM leads_canonical l
  INNER JOIN propostas_periodo pp ON l.cep_num_key IS NOT NULL AND l.cep_num_key = pp.cep_num_key
  UNION SELECT l.lead_key, pp.id FROM leads_canonical l
  INNER JOIN propostas_periodo pp ON l.email_norm IS NOT NULL AND l.email_norm = pp.email_norm
),
propostas_validas AS (
  SELECT DISTINCT pm.lead_key, pm.proposta_id FROM propostas_match pm
  INNER JOIN leads_canonical lc ON lc.lead_key = pm.lead_key
  INNER JOIN propostas_periodo pp ON pp.id = pm.proposta_id
  WHERE pp.created_at >= lc.created_at
),
propostas_por_lead AS (
  SELECT lead_key, COUNT(*)::int AS total_propostas FROM propostas_validas GROUP BY lead_key
)
SELECT 'propostas_geradas' AS kpi, l.cohorte, COUNT(*)::int AS valor
FROM leads_canonical l
INNER JOIN propostas_por_lead p ON p.lead_key = l.lead_key AND p.total_propostas > 0
GROUP BY l.cohorte ORDER BY l.cohorte;
