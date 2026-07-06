-- =============================================================================
-- Lista Lead Clientes v2 (DBeaver) — newClientes
-- Context: Context/kpis-clientes-dashboard.md
-- Node-RED: NodeRED/lista-lead-clientes.js
--
-- COMO USAR:
--   1. Ajuste cfg (datas, paginação, status_venda).
--   2. Execute tudo (WITH … até o ;).
--   3. Coluna content = JSON igual Node-RED.
--   4. Para tabela plana, use lista-lead-clientes-dbeaver-tabela.sql
--
-- Requer: f_str_numero() no banco.
-- =============================================================================

WITH
cfg AS (
  SELECT
    DATE '2026-06-01' AS start_a,
    DATE '2026-06-30' AS end_a,
    1   AS page,
    50  AS per_page,
    NULL::text AS search,
    -- Filtro status_venda (vazio = todos). KPI usa LIBERADA e LIBERADO.
    ARRAY['LIBERADO', 'LIBERADA']::text[] AS status_venda_filter,
    NULL::text[] AS status_cliente_filter
),

cfg_calc AS (
  SELECT
    *,
    GREATEST(page, 1) AS page_safe,
    GREATEST(per_page, 1) AS per_page_safe,
    (GREATEST(page, 1) - 1) * GREATEST(per_page, 1) AS offset_rows
  FROM cfg
),

-- ─── Base unificada + dedup ─────────────────────────────────────────────────
leads_base_list AS (
  SELECT
    'cliente:' || c.id::text AS lead_key,
    c.created_at,
    c.ws_channel_id,
    c.origem,
    NULLIF(TRIM(c.nome), '') AS nome,
    c.email,
    NULLIF(TRIM(c.telefone), '') AS telefone,
    c.utm_source,
    c.utm_medium,
    c.utm_campaign,
    c.utm_content,
    c.utm_term,
    NULLIF(LOWER(TRIM(c.email)), '') AS email_norm,
    NULLIF(f_str_numero(c.telefone), '') AS telefone_norm,
    NULLIF(f_str_numero(c.cpfcnpj), '') AS cpf_norm,
    NULLIF(TRIM(c.uc_codigo_instalacao), '') AS uc_norm,
    CASE
      WHEN c.cep IS NOT NULL AND c.numero IS NOT NULL
      THEN c.cep::text || '#' || c.numero::text
      ELSE NULL
    END AS cep_num_key,
    c.cep,
    c.numero
  FROM leads.clientes c
  CROSS JOIN cfg
  WHERE c.created_at >= cfg.start_a
    AND c.created_at < cfg.end_a + interval '1 day'
    AND c.origem IS DISTINCT FROM 'coonecta'

  UNION ALL

  SELECT
    'contato:' || ct.id::text,
    ct.created_at,
    NULL::text,
    'LP'::varchar(250) AS origem,
    NULL::text AS nome,
    NULLIF(TRIM(ct.telefone), '') AS telefone,
    NULL::text, NULL::text, NULL::text, NULL::text, NULL::text,
    NULLIF(LOWER(TRIM(ct.email)), ''),
    NULLIF(f_str_numero(ct.telefone), ''),
    NULL::text,
    NULL::text,
    NULL::text,
    NULL::text,
    NULL::text
  FROM leads.clientes_contatos ct
  CROSS JOIN cfg
  WHERE (
      NULLIF(LOWER(TRIM(ct.email)), '') IS NOT NULL
      OR NULLIF(f_str_numero(ct.telefone), '') IS NOT NULL
    )
    AND ct.created_at >= cfg.start_a
    AND ct.created_at < cfg.end_a + interval '1 day'
    AND NOT EXISTS (
      SELECT 1 FROM leads.clientes c2
      WHERE c2.origem IS DISTINCT FROM 'coonecta'
        AND (
        NULLIF(LOWER(TRIM(c2.email)), '') IS NOT NULL
        AND NULLIF(LOWER(TRIM(c2.email)), '') = NULLIF(LOWER(TRIM(ct.email)), '')
      )
      OR (
        NULLIF(f_str_numero(c2.telefone), '') IS NOT NULL
        AND NULLIF(f_str_numero(c2.telefone), '') = NULLIF(f_str_numero(ct.telefone), '')
      )
    )
),
leads_coorte_list AS (
  SELECT lb.*,
    CASE WHEN lb.ws_channel_id IS NOT NULL OR COALESCE(lb.origem, 'LP') <> 'LP' THEN 'lex' ELSE 'self_sale' END AS cohorte,
    COALESCE(lb.email_norm, lb.telefone_norm) AS lead_dedup_key
  FROM leads_base_list lb
),
leads_canonical_list AS (
  (
    SELECT DISTINCT ON (lb.lead_dedup_key) lb.*
    FROM leads_coorte_list lb
    WHERE lb.lead_dedup_key IS NOT NULL
    ORDER BY lb.lead_dedup_key, lb.created_at DESC, lb.lead_key DESC
  )
  UNION ALL
  ( SELECT lb.* FROM leads_coorte_list lb WHERE lb.lead_dedup_key IS NULL )
),

-- ─── Match propostas / vendas (v2) ─────────────────────────────────────────
propostas_match_raw_list AS (
  SELECT l.lead_key, p.id AS proposta_id, 1 AS match_rank
  FROM leads_canonical_list l
  JOIN public.propostas p ON l.cpf_norm IS NOT NULL
   AND l.cpf_norm = NULLIF(f_str_numero(p.dados_cliente->>'cpfCnpj'), '')
  UNION ALL
  SELECT l.lead_key, p.id, 1 FROM leads_canonical_list l
  JOIN public.propostas p ON l.cpf_norm IS NOT NULL
   AND l.cpf_norm = NULLIF(f_str_numero(p.cliente_complemento->>'cpfCnpj'), '')
  UNION ALL
  SELECT l.lead_key, p.id, 2 FROM leads_canonical_list l
  JOIN public.propostas p ON l.cep_num_key IS NOT NULL
   AND p.cep IS NOT NULL AND p.numero IS NOT NULL
   AND l.cep_num_key = (p.cep::text || '#' || p.numero::text)
  UNION ALL
  SELECT l.lead_key, p.id, 3 FROM leads_canonical_list l
  JOIN public.propostas p ON l.email_norm IS NOT NULL
   AND l.email_norm = NULLIF(LOWER(TRIM(COALESCE(
         p.dados_cliente->>'email', p.dados_cliente->>'Email', p.cliente_complemento->>'email'
       ))), '')
),
propostas_validas_list AS (
  SELECT pmr.lead_key, pmr.proposta_id, pmr.match_rank
  FROM propostas_match_raw_list pmr
  JOIN leads_canonical_list lc ON lc.lead_key = pmr.lead_key
  JOIN public.propostas p ON p.id = pmr.proposta_id
  CROSS JOIN cfg
  WHERE p.created_at >= lc.created_at
    AND p.created_at::date >= cfg.start_a
    AND p.created_at::date <= cfg.end_a
),
propostas_pares_list AS (
  SELECT DISTINCT ON (lead_key, proposta_id) lead_key, proposta_id, match_rank
  FROM propostas_validas_list
  ORDER BY lead_key, proposta_id, match_rank ASC
),
propostas_por_lead_list AS (
  SELECT lead_key, COUNT(DISTINCT proposta_id)::int AS total_propostas
  FROM propostas_pares_list GROUP BY lead_key
),

public_clientes_candidatos_list AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         pc.id AS public_cliente_id, pc.codigoproposta,
         pc.created_at AS pc_created_at, 1 AS match_rank
  FROM leads_canonical_list lc
  JOIN public.clientes pc ON lc.cpf_norm IS NOT NULL
   AND lc.cpf_norm = NULLIF(f_str_numero(pc.cpfcnpj), '')
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.id, pc.codigoproposta, pc.created_at, 2
  FROM leads_canonical_list lc
  JOIN public.clientes pc ON lc.cep_num_key IS NOT NULL
   AND pc.cep IS NOT NULL AND pc.numero IS NOT NULL
   AND lc.cep_num_key = (pc.cep::text || '#' || pc.numero::text)
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.id, pc.codigoproposta, pc.created_at, 3
  FROM leads_canonical_list lc
  JOIN public.clientes pc ON lc.email_norm IS NOT NULL
   AND NULLIF(LOWER(TRIM(pc.email)), '') IS NOT NULL
   AND lc.email_norm = NULLIF(LOWER(TRIM(pc.email)), '')
),

vendas_candidatos_list AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         v.codigoproposta, v.status, p.datavenda AS data_venda_efetiva, 1 AS match_rank
  FROM leads_canonical_list lc
  JOIN public.vendas v ON lc.cpf_norm IS NOT NULL AND v.cpfcnpj IS NOT NULL
   AND lc.cpf_norm = NULLIF(f_str_numero(v.cpfcnpj), '')
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  UNION ALL
  SELECT lc.lead_key, lc.created_at, v.codigoproposta, v.status, p.datavenda, pcc.match_rank
  FROM leads_canonical_list lc
  JOIN public_clientes_candidatos_list pcc ON pcc.lead_key = lc.lead_key
  JOIN public.vendas v ON pcc.codigoproposta IS NOT NULL AND v.codigoproposta = pcc.codigoproposta
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  UNION ALL
  SELECT lc.lead_key, lc.created_at, v.codigoproposta, v.status, p.datavenda, 2
  FROM leads_canonical_list lc
  JOIN public.vendas v ON v.codigoproposta IS NOT NULL
  JOIN public.clientes pc ON pc.codigoproposta = v.codigoproposta
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  WHERE lc.cep IS NOT NULL AND lc.numero IS NOT NULL
    AND pc.cep IS NOT NULL AND pc.numero IS NOT NULL
    AND lc.cep = pc.cep AND lc.numero::text = pc.numero::text
),
vendas_validas_list AS (
  SELECT vc.*
  FROM vendas_candidatos_list vc
  CROSS JOIN cfg
  WHERE vc.data_venda_efetiva IS NOT NULL
    AND vc.data_venda_efetiva::date >= vc.lead_created_at::date
    AND vc.data_venda_efetiva::date >= cfg.start_a
    AND vc.data_venda_efetiva::date <= cfg.end_a
),
venda_canonica_list AS (
  SELECT DISTINCT ON (lead_key)
    lead_key, codigoproposta, status, data_venda_efetiva, match_rank
  FROM vendas_validas_list
  ORDER BY lead_key,
    CASE WHEN status IN ('LIBERADA', 'LIBERADO') THEN 0 ELSE 1 END,
    match_rank ASC,
    data_venda_efetiva DESC NULLS LAST,
    codigoproposta DESC NULLS LAST
),

public_cliente_fallback_list AS (
  SELECT DISTINCT ON (pcc.lead_key)
    pcc.lead_key, pcc.public_cliente_id, pcc.pc_created_at,
    pcc.codigoproposta, pcc.match_rank
  FROM public_clientes_candidatos_list pcc
  ORDER BY pcc.lead_key, pcc.match_rank ASC,
    pcc.pc_created_at DESC NULLS LAST, pcc.public_cliente_id DESC
),

base_rows AS (
  SELECT
    lb.lead_key AS id,
    lb.nome,
    lb.email,
    lb.telefone,
    lb.cohorte,
    lb.utm_source,
    lb.utm_medium,
    lb.utm_campaign,
    lb.utm_content,
    lb.utm_term,
    lb.created_at AS lead_created_at,
    COALESCE(pc_venda.id, pc_fb.public_cliente_id) AS public_cliente_id,
    COALESCE(pc_venda.created_at, pc_fb.pc_created_at) AS data_cadastro_public,
    COALESCE(vc.codigoproposta, pc_fb.codigoproposta) AS codigo_proposta_public,
    vc.data_venda_efetiva,
    vc.status AS venda_status,
    CASE
      WHEN COALESCE(pc_venda.id, pc_fb.public_cliente_id) IS NULL THEN NULL
      WHEN vc.status IS NOT NULL AND vc.status ILIKE '%CANCEL%' THEN 'cancelado'
      WHEN EXISTS (
        SELECT 1 FROM public.faturas f
        WHERE f.cliente_id = COALESCE(pc_venda.id, pc_fb.public_cliente_id)
          AND f.status_id = 6
      ) THEN 'inadimplente'
      ELSE 'ativo'
    END AS status_cliente
  FROM leads_canonical_list lb
  LEFT JOIN venda_canonica_list vc ON vc.lead_key = lb.lead_key
  LEFT JOIN public.clientes pc_venda ON pc_venda.codigoproposta = vc.codigoproposta
  LEFT JOIN public_cliente_fallback_list pc_fb
    ON pc_fb.lead_key = lb.lead_key AND vc.codigoproposta IS NULL
  CROSS JOIN cfg
  WHERE (
      cfg.search IS NULL OR btrim(cfg.search) = ''
      OR COALESCE(lb.nome, '') ILIKE '%' || cfg.search || '%'
      OR COALESCE(lb.email, '') ILIKE '%' || cfg.search || '%'
      OR COALESCE(lb.telefone, '') ILIKE '%' || cfg.search || '%'
      OR COALESCE(lb.utm_source, '') ILIKE '%' || cfg.search || '%'
      OR COALESCE(lb.utm_medium, '') ILIKE '%' || cfg.search || '%'
      OR COALESCE(lb.utm_campaign, '') ILIKE '%' || cfg.search || '%'
      OR COALESCE(lb.utm_content, '') ILIKE '%' || cfg.search || '%'
      OR COALESCE(lb.utm_term, '') ILIKE '%' || cfg.search || '%'
    )
),

filtered AS (
  SELECT br.*
  FROM base_rows br
  CROSS JOIN cfg
  WHERE (
      cfg.status_venda_filter IS NULL
      OR cardinality(cfg.status_venda_filter) = 0
      OR br.venda_status = ANY(cfg.status_venda_filter)
    )
    AND (
      cfg.status_cliente_filter IS NULL
      OR cardinality(cfg.status_cliente_filter) = 0
      OR br.status_cliente = ANY(cfg.status_cliente_filter)
    )
),

debug AS (
  SELECT
    c.start_a, c.end_a,
    c.status_venda_filter,
    (SELECT COUNT(*)::int FROM leads_base_list) AS leads_base,
    (SELECT COUNT(*)::int FROM leads_canonical_list) AS leads_canonical,
    (SELECT COUNT(*)::int FROM base_rows) AS base_rows,
    (SELECT COUNT(*)::int FROM filtered) AS filtered_rows
  FROM cfg c
),

utm_source_options AS (
  SELECT DISTINCT NULLIF(TRIM(utm_source), '') AS value
  FROM base_rows WHERE NULLIF(TRIM(utm_source), '') IS NOT NULL
),
utm_medium_options AS (
  SELECT DISTINCT NULLIF(TRIM(utm_medium), '') AS value
  FROM base_rows WHERE NULLIF(TRIM(utm_medium), '') IS NOT NULL
),
utm_campaign_options AS (
  SELECT DISTINCT NULLIF(TRIM(utm_campaign), '') AS value
  FROM base_rows WHERE NULLIF(TRIM(utm_campaign), '') IS NOT NULL
),
utm_content_options AS (
  SELECT DISTINCT NULLIF(TRIM(utm_content), '') AS value
  FROM base_rows WHERE NULLIF(TRIM(utm_content), '') IS NOT NULL
),
utm_term_options AS (
  SELECT DISTINCT NULLIF(TRIM(utm_term), '') AS value
  FROM base_rows WHERE NULLIF(TRIM(utm_term), '') IS NOT NULL
),
status_cliente_options AS (
  SELECT DISTINCT NULLIF(TRIM(status_cliente), '') AS value
  FROM base_rows WHERE NULLIF(TRIM(status_cliente), '') IS NOT NULL
),
status_venda_options AS (
  SELECT DISTINCT NULLIF(TRIM(venda_status), '') AS value
  FROM base_rows WHERE NULLIF(TRIM(venda_status), '') IS NOT NULL
),
paged AS (
  SELECT f.*
  FROM filtered f
  CROSS JOIN cfg_calc cc
  ORDER BY f.lead_created_at DESC, f.id DESC
  LIMIT (SELECT per_page_safe FROM cfg_calc)
  OFFSET (SELECT offset_rows FROM cfg_calc)
)

SELECT json_build_object(
  'debug', (SELECT row_to_json(d) FROM debug d),
  'cfg', (SELECT json_build_object(
    'start_a', start_a, 'end_a', end_a,
    'page', page, 'per_page', per_page,
    'status_venda_filter', status_venda_filter,
    'search', search
  ) FROM cfg),
  'utmOptions', json_build_object(
    'utm_source', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM utm_source_options),
    'utm_medium', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM utm_medium_options),
    'utm_campaign', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM utm_campaign_options),
    'utm_content', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM utm_content_options),
    'utm_term', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM utm_term_options)
  ),
  'statusOptions', json_build_object(
    'status_cliente', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM status_cliente_options),
    'status_venda', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM status_venda_options)
  ),
  'rows', (
    SELECT COALESCE(json_agg(
      json_build_object(
        'id', p.id,
        'nome', p.nome,
        'email', p.email,
        'telefone', p.telefone,
        'cohorte', p.cohorte,
        'utm_source', p.utm_source,
        'utm_medium', p.utm_medium,
        'utm_campaign', p.utm_campaign,
        'utm_content', p.utm_content,
        'utm_term', p.utm_term,
        'lead_created_at', p.lead_created_at,
        'data_cadastro', p.data_cadastro_public,
        'data_venda', p.data_venda_efetiva,
        'codigo_proposta', p.codigo_proposta_public,
        'status_cliente', p.status_cliente,
        'status_venda', p.venda_status
      )
      ORDER BY p.lead_created_at DESC, p.id DESC
    ), '[]'::json)
    FROM paged p
  ),
  'pagination', json_build_object(
    'totalItems', (SELECT COUNT(*)::int FROM filtered),
    'currentPage', (SELECT page_safe FROM cfg_calc),
    'perPage', (SELECT per_page_safe FROM cfg_calc)
  )
) AS content;
