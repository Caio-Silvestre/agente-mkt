-- =============================================================================
-- AUDITORIA KPI — vendas_realizadas por coorte (Lead Cliente)
-- tem_venda = status NOT ILIKE '%CANCEL%'; âncora propostas.datavenda
-- =============================================================================

WITH cfg AS (SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a),
clientes_emails AS (
  SELECT DISTINCT NULLIF(LOWER(TRIM(email)), '') AS v FROM leads.clientes WHERE NULLIF(LOWER(TRIM(email)), '') IS NOT NULL
    AND origem IS DISTINCT FROM 'coonecta'
),
clientes_telefones AS (
  SELECT DISTINCT NULLIF(f_str_numero(telefone), '') AS v FROM leads.clientes WHERE NULLIF(f_str_numero(telefone), '') IS NOT NULL
    AND origem IS DISTINCT FROM 'coonecta'
),
leads_base AS (
  SELECT 'cliente:' || c.id::text AS lead_key, c.created_at, c.ws_channel_id, c.origem,
    NULLIF(LOWER(TRIM(c.email)), '') AS email_norm, NULLIF(f_str_numero(c.telefone), '') AS telefone_norm,
    NULLIF(f_str_numero(c.cpfcnpj), '') AS cpf_norm,
    CASE WHEN c.cep IS NOT NULL AND c.numero IS NOT NULL THEN c.cep::text || '#' || c.numero::text END AS cep_num_key,
    c.cep, c.numero
  FROM leads.clientes c CROSS JOIN cfg
  WHERE c.created_at >= cfg.start_a AND c.created_at < cfg.end_a + interval '1 day'
    AND c.origem IS DISTINCT FROM 'coonecta'
  UNION ALL
  SELECT 'contato:' || ct.id::text, ct.created_at, NULL,
    'LP'::varchar(250),
    NULLIF(LOWER(TRIM(ct.email)), ''), NULLIF(f_str_numero(ct.telefone), ''),
    NULL::text, NULL::text, NULL::text, NULL::text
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
vendas_periodo AS (
  SELECT v.codigoproposta, v.status, NULLIF(f_str_numero(v.cpfcnpj), '') AS cpf_norm,
    p.datavenda AS data_venda_efetiva
  FROM public.vendas v
  INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  CROSS JOIN cfg
  WHERE p.datavenda IS NOT NULL AND p.datavenda::date BETWEEN cfg.start_a AND cfg.end_a
),
public_clientes_candidatos AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at, pc.codigoproposta, 1 AS match_rank
  FROM leads_canonical lc
  INNER JOIN public.clientes pc ON lc.cpf_norm IS NOT NULL AND lc.cpf_norm = NULLIF(f_str_numero(pc.cpfcnpj), '')
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.codigoproposta, 2
  FROM leads_canonical lc
  INNER JOIN public.clientes pc ON lc.cep_num_key IS NOT NULL AND lc.cep_num_key = (pc.cep::text || '#' || pc.numero::text)
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.codigoproposta, 3
  FROM leads_canonical lc
  INNER JOIN public.clientes pc ON lc.email_norm IS NOT NULL AND lc.email_norm = NULLIF(LOWER(TRIM(pc.email)), '')
),
vendas_candidatos AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at, vp.codigoproposta, vp.status, vp.data_venda_efetiva
  FROM leads_canonical lc
  INNER JOIN vendas_periodo vp ON lc.cpf_norm IS NOT NULL AND lc.cpf_norm = vp.cpf_norm
  UNION ALL
  SELECT lc.lead_key, lc.created_at, vp.codigoproposta, vp.status, vp.data_venda_efetiva
  FROM leads_canonical lc
  INNER JOIN public_clientes_candidatos pcc ON pcc.lead_key = lc.lead_key
  INNER JOIN vendas_periodo vp ON vp.codigoproposta = pcc.codigoproposta
  UNION ALL
  SELECT lc.lead_key, lc.created_at, vp.codigoproposta, vp.status, vp.data_venda_efetiva
  FROM leads_canonical lc
  INNER JOIN public.clientes pc ON lc.cep IS NOT NULL AND lc.numero IS NOT NULL
    AND lc.cep = pc.cep AND lc.numero::text = pc.numero::text
  INNER JOIN vendas_periodo vp ON vp.codigoproposta = pc.codigoproposta
),
vendas_validas AS (
  SELECT * FROM vendas_candidatos WHERE data_venda_efetiva::date >= lead_created_at::date
),
vendas_flags AS (
  SELECT lead_key,
    BOOL_OR(status IS NOT NULL AND status NOT ILIKE '%CANCEL%') AS tem_venda
  FROM vendas_validas GROUP BY lead_key
)
SELECT 'vendas_realizadas' AS kpi, l.cohorte, COUNT(*) FILTER (WHERE v.tem_venda)::int AS valor
FROM leads_canonical l
LEFT JOIN vendas_flags v ON v.lead_key = l.lead_key
GROUP BY l.cohorte ORDER BY l.cohorte;
