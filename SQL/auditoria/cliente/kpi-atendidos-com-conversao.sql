-- =============================================================================
-- AUDITORIA KPI — atendidos com conversão (Lead Cliente, coorte lex)
-- atendidos_periodo_com_proposta | _com_venda | _com_venda_liberada
-- =============================================================================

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
lex_chat AS (
  SELECT l.lead_key,
    EXISTS (
      SELECT 1 FROM leads.chat_messages cm
      WHERE cm.channel_id = l.ws_channel_id AND cm.id_lex IS NOT NULL
        AND ((cm.content IS NOT NULL AND cm.content NOT IN (
          'Lead entrou no chat', 'Lead saiu do chat', 'Consultor entrou no chat', 'Consultor saiu no chat'))
          OR cm.attachment_url IS NOT NULL)
      LIMIT 1
    ) AS lex_interagiu
  FROM leads_canonical l
  WHERE l.cohorte = 'lex' AND l.ws_channel_id IS NOT NULL
),
propostas_periodo AS (
  SELECT p.id, p.created_at,
    NULLIF(f_str_numero(p.dados_cliente->>'cpfCnpj'), '') AS cpf_dc,
    NULLIF(f_str_numero(p.cliente_complemento->>'cpfCnpj'), '') AS cpf_cc,
    CASE WHEN p.cep IS NOT NULL AND p.numero IS NOT NULL THEN p.cep::text || '#' || p.numero::text END AS cep_num_key,
    NULLIF(LOWER(TRIM(COALESCE(p.dados_cliente->>'email', p.dados_cliente->>'Email', p.cliente_complemento->>'email'))), '') AS email_norm
  FROM public.propostas p CROSS JOIN cfg WHERE p.created_at::date BETWEEN cfg.start_a AND cfg.end_a
),
propostas_match AS (
  SELECT l.lead_key, pp.id FROM leads_canonical l INNER JOIN propostas_periodo pp ON l.cpf_norm IS NOT NULL AND l.cpf_norm IN (pp.cpf_dc, pp.cpf_cc)
  UNION SELECT l.lead_key, pp.id FROM leads_canonical l INNER JOIN propostas_periodo pp ON l.cep_num_key IS NOT NULL AND l.cep_num_key = pp.cep_num_key
  UNION SELECT l.lead_key, pp.id FROM leads_canonical l INNER JOIN propostas_periodo pp ON l.email_norm IS NOT NULL AND l.email_norm = pp.email_norm
),
propostas_por_lead AS (
  SELECT pm.lead_key, COUNT(DISTINCT pm.id)::int AS total_propostas
  FROM propostas_match pm
  INNER JOIN leads_canonical lc ON lc.lead_key = pm.lead_key
  INNER JOIN propostas_periodo pp ON pp.id = pm.id
  WHERE pp.created_at >= lc.created_at
  GROUP BY pm.lead_key
),
vendas_periodo AS (
  SELECT v.codigoproposta, v.status, NULLIF(f_str_numero(v.cpfcnpj), '') AS cpf_norm, p.datavenda AS data_venda_efetiva
  FROM public.vendas v INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  CROSS JOIN cfg WHERE p.datavenda IS NOT NULL AND p.datavenda::date BETWEEN cfg.start_a AND cfg.end_a
),
public_clientes_candidatos AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at, pc.codigoproposta FROM leads_canonical lc
  INNER JOIN public.clientes pc ON lc.cpf_norm IS NOT NULL AND lc.cpf_norm = NULLIF(f_str_numero(pc.cpfcnpj), '')
  UNION ALL SELECT lc.lead_key, lc.created_at, pc.codigoproposta FROM leads_canonical lc
  INNER JOIN public.clientes pc ON lc.cep_num_key IS NOT NULL AND lc.cep_num_key = (pc.cep::text || '#' || pc.numero::text)
  UNION ALL SELECT lc.lead_key, lc.created_at, pc.codigoproposta FROM leads_canonical lc
  INNER JOIN public.clientes pc ON lc.email_norm IS NOT NULL AND lc.email_norm = NULLIF(LOWER(TRIM(pc.email)), '')
),
vendas_candidatos AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at, vp.status, vp.data_venda_efetiva
  FROM leads_canonical lc INNER JOIN vendas_periodo vp ON lc.cpf_norm IS NOT NULL AND lc.cpf_norm = vp.cpf_norm
  UNION ALL SELECT lc.lead_key, lc.created_at, vp.status, vp.data_venda_efetiva FROM leads_canonical lc
  INNER JOIN public_clientes_candidatos pcc ON pcc.lead_key = lc.lead_key INNER JOIN vendas_periodo vp ON vp.codigoproposta = pcc.codigoproposta
  UNION ALL SELECT lc.lead_key, lc.created_at, vp.status, vp.data_venda_efetiva FROM leads_canonical lc
  INNER JOIN public.clientes pc ON lc.cep IS NOT NULL AND lc.numero IS NOT NULL AND lc.cep = pc.cep AND lc.numero::text = pc.numero::text
  INNER JOIN vendas_periodo vp ON vp.codigoproposta = pc.codigoproposta
),
vendas_flags AS (
  SELECT lead_key,
    BOOL_OR(status IS NOT NULL AND status NOT ILIKE '%CANCEL%') AS tem_venda,
    BOOL_OR(status IN ('LIBERADA', 'LIBERADO')) AS tem_liberada
  FROM vendas_candidatos WHERE data_venda_efetiva::date >= lead_created_at::date
  GROUP BY lead_key
),
atendidos AS (
  SELECT x.lead_key, p.total_propostas, v.tem_venda, v.tem_liberada
  FROM lex_chat x
  INNER JOIN leads_canonical l ON l.lead_key = x.lead_key
  LEFT JOIN propostas_por_lead p ON p.lead_key = x.lead_key
  LEFT JOIN vendas_flags v ON v.lead_key = x.lead_key
  WHERE x.lex_interagiu
)
SELECT kpi, COUNT(*)::int AS valor FROM (
  SELECT 'atendidos_periodo_com_proposta' AS kpi FROM atendidos WHERE COALESCE(total_propostas, 0) > 0
  UNION ALL SELECT 'atendidos_periodo_com_venda' FROM atendidos WHERE tem_venda
  UNION ALL SELECT 'atendidos_periodo_com_venda_liberada' FROM atendidos WHERE tem_liberada
) t GROUP BY kpi ORDER BY kpi;
