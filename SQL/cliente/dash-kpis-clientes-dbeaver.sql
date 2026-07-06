-- =============================================================================
-- Dashboard KPIs — Lead Cliente v2 (DBeaver)
-- Context: Context/kpis-clientes-dashboard.md
-- Node-RED: NodeRED/kpi-lead-clientes.js
--
-- COMO USAR:
--   1. Ajuste as datas em cfg (período A e B para comparar).
--   2. Execute o bloco principal → coluna content (JSON igual ao Node-RED).
--   3. Execute o bloco "Resumo legível" ou "Auditoria vendas liberadas".
--
-- Requer: f_str_numero() no banco.
--
-- ZEROS NO PERÍODO A? Rode primeiro dash-kpis-clientes-dbeaver-diagnostico.sql
-- e confira o ANO/MÊS dos leads. Ajuste start_a / end_a abaixo.
-- =============================================================================

-- ─── PARÂMETROS (edite aqui) ───────────────────────────────────────────────
WITH
cfg AS (
  SELECT
    -- Opção 1: mês corrente (descomente se preferir)
    -- date_trunc('month', CURRENT_DATE)::date AS start_a,
    -- (date_trunc('month', CURRENT_DATE) + interval '1 month' - interval '1 day')::date AS end_a,
    -- Opção 2: intervalo fixo (confira o ANO no diagnóstico!)
    DATE '2026-06-01' AS start_a,
    DATE '2026-06-30' AS end_a,
    DATE '2026-05-01' AS start_b,
    DATE '2026-05-31' AS end_b
),

params AS (
  SELECT
    date_trunc('day', now()) AS dia_ini,
    date_trunc('day', now()) + interval '1 day' AS dia_fim
),

-- ─── Atendimento RT (escopo leads.clientes) ───────────────────────────────
canais_cliente AS (
  SELECT DISTINCT c.ws_channel_id AS channel_id
  FROM leads.clientes c
  WHERE c.ws_channel_id IS NOT NULL
    AND c.origem IS DISTINCT FROM 'coonecta'
),
canais_realtime AS (
  SELECT
    cm.channel_id,
    BOOL_OR(cm.token_cliente IS NOT NULL) AS tem_cliente,
    BOOL_OR(
      cm.id_lex IS NOT NULL
      AND (
        (cm.content IS NOT NULL AND cm.content NOT IN (
          'Lead entrou no chat', 'Lead saiu do chat',
          'Consultor entrou no chat', 'Consultor saiu no chat'
        ))
        OR cm.attachment_url IS NOT NULL
      )
    ) AS tem_lex,
    (ARRAY_AGG(cm.is_online ORDER BY cm.created_at DESC, cm.id DESC))[1] AS is_online_atual
  FROM leads.chat_messages cm
  INNER JOIN canais_cliente cc ON cc.channel_id = cm.channel_id
  WHERE cm.channel_id IS NOT NULL
  GROUP BY cm.channel_id
),
leads_atendimento AS (
  SELECT * FROM canais_realtime WHERE tem_cliente = true
),

-- ═══════════════════════════════════════════════════════════════════════════
-- PERÍODO A
-- ═══════════════════════════════════════════════════════════════════════════
leads_base_a AS (
  SELECT
    'cliente:' || c.id::text AS lead_key,
    c.created_at,
    c.ws_channel_id,
    c.origem,
    NULLIF(LOWER(TRIM(c.email)), '') AS email_norm,
    NULLIF(f_str_numero(c.telefone), '') AS telefone_norm,
    NULLIF(f_str_numero(c.cpfcnpj), '') AS cpf_norm,
    CASE WHEN c.cep IS NOT NULL AND c.numero IS NOT NULL
         THEN c.cep::text || '#' || c.numero::text ELSE NULL END AS cep_num_key,
    c.cep, c.numero
  FROM leads.clientes c
  CROSS JOIN cfg
  WHERE c.created_at >= cfg.start_a
    AND c.created_at < cfg.end_a + interval '1 day'
    AND c.origem IS DISTINCT FROM 'coonecta'

  UNION ALL

  SELECT
    'contato:' || ct.id::text,
    ct.created_at,
    NULL::text AS ws_channel_id,
    'LP'::varchar(250) AS origem,
    NULLIF(LOWER(TRIM(ct.email)), '') AS email_norm,
    NULLIF(f_str_numero(ct.telefone), '') AS telefone_norm,
    NULL::text AS cpf_norm,
    NULL::text AS cep_num_key,
    NULL::text AS cep,
    NULL::text AS numero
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
leads_coorte_a AS (
  SELECT lb.*,
    CASE WHEN lb.ws_channel_id IS NOT NULL OR COALESCE(lb.origem, 'LP') <> 'LP' THEN 'lex' ELSE 'self_sale' END AS cohorte,
    COALESCE(lb.email_norm, lb.telefone_norm) AS lead_dedup_key
  FROM leads_base_a lb
),
leads_total_por_coorte_a AS (
  SELECT cohorte, COUNT(*)::int AS total_leads
  FROM leads_coorte_a GROUP BY cohorte
),
leads_canonical_a AS (
  (
    SELECT DISTINCT ON (lb.lead_dedup_key) lb.*
    FROM leads_coorte_a lb
    WHERE lb.lead_dedup_key IS NOT NULL
    ORDER BY lb.lead_dedup_key, lb.created_at DESC, lb.lead_key DESC
  )
  UNION ALL
  ( SELECT lb.* FROM leads_coorte_a lb WHERE lb.lead_dedup_key IS NULL )
),
leads_email_dedup_a AS (
  SELECT * FROM leads_canonical_a WHERE lead_dedup_key IS NOT NULL
),

propostas_match_raw_a AS (
  SELECT l.lead_key, p.id AS proposta_id, 1 AS match_rank
  FROM leads_canonical_a l
  JOIN public.propostas p ON l.cpf_norm IS NOT NULL
   AND l.cpf_norm = NULLIF(f_str_numero(p.dados_cliente->>'cpfCnpj'), '')
  UNION ALL
  SELECT l.lead_key, p.id, 1
  FROM leads_canonical_a l
  JOIN public.propostas p ON l.cpf_norm IS NOT NULL
   AND l.cpf_norm = NULLIF(f_str_numero(p.cliente_complemento->>'cpfCnpj'), '')
  UNION ALL
  SELECT l.lead_key, p.id, 2
  FROM leads_canonical_a l
  JOIN public.propostas p ON l.cep_num_key IS NOT NULL
   AND p.cep IS NOT NULL AND p.numero IS NOT NULL
   AND l.cep_num_key = (p.cep::text || '#' || p.numero::text)
  UNION ALL
  SELECT l.lead_key, p.id, 3
  FROM leads_canonical_a l
  JOIN public.propostas p ON l.email_norm IS NOT NULL
   AND l.email_norm = NULLIF(LOWER(TRIM(COALESCE(
         p.dados_cliente->>'email', p.dados_cliente->>'Email', p.cliente_complemento->>'email'
       ))), '')
),
propostas_validas_a AS (
  SELECT pmr.lead_key, pmr.proposta_id, pmr.match_rank
  FROM propostas_match_raw_a pmr
  JOIN leads_canonical_a lc ON lc.lead_key = pmr.lead_key
  JOIN public.propostas p ON p.id = pmr.proposta_id
  CROSS JOIN cfg
  WHERE p.created_at >= lc.created_at
    AND p.created_at::date >= cfg.start_a
    AND p.created_at::date <= cfg.end_a
),
propostas_pares_a AS (
  SELECT DISTINCT ON (lead_key, proposta_id) lead_key, proposta_id, match_rank
  FROM propostas_validas_a
  ORDER BY lead_key, proposta_id, match_rank ASC
),
propostas_por_lead_a AS (
  SELECT lead_key, COUNT(DISTINCT proposta_id)::int AS total_propostas
  FROM propostas_pares_a GROUP BY lead_key
),

public_clientes_candidatos_a AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         pc.codigoproposta, 1 AS match_rank
  FROM leads_canonical_a lc
  JOIN public.clientes pc ON lc.cpf_norm IS NOT NULL
   AND lc.cpf_norm = NULLIF(f_str_numero(pc.cpfcnpj), '')
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.codigoproposta, 2
  FROM leads_canonical_a lc
  JOIN public.clientes pc ON lc.cep_num_key IS NOT NULL
   AND pc.cep IS NOT NULL AND pc.numero IS NOT NULL
   AND lc.cep_num_key = (pc.cep::text || '#' || pc.numero::text)
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.codigoproposta, 3
  FROM leads_canonical_a lc
  JOIN public.clientes pc ON lc.email_norm IS NOT NULL
   AND NULLIF(LOWER(TRIM(pc.email)), '') IS NOT NULL
   AND lc.email_norm = NULLIF(LOWER(TRIM(pc.email)), '')
),

vendas_candidatos_a AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         v.codigoproposta, v.status, p.datavenda AS data_venda_efetiva, 1 AS match_rank
  FROM leads_canonical_a lc
  JOIN public.vendas v ON lc.cpf_norm IS NOT NULL AND v.cpfcnpj IS NOT NULL
   AND lc.cpf_norm = NULLIF(f_str_numero(v.cpfcnpj), '')
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  UNION ALL
  SELECT lc.lead_key, lc.created_at, v.codigoproposta, v.status, p.datavenda, pcc.match_rank
  FROM leads_canonical_a lc
  JOIN public_clientes_candidatos_a pcc ON pcc.lead_key = lc.lead_key
  JOIN public.vendas v ON pcc.codigoproposta IS NOT NULL AND v.codigoproposta = pcc.codigoproposta
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  UNION ALL
  SELECT lc.lead_key, lc.created_at, v.codigoproposta, v.status, p.datavenda, 2
  FROM leads_canonical_a lc
  JOIN public.vendas v ON v.codigoproposta IS NOT NULL
  JOIN public.clientes pc ON pc.codigoproposta = v.codigoproposta
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  WHERE lc.cep IS NOT NULL AND lc.numero IS NOT NULL
    AND pc.cep IS NOT NULL AND pc.numero IS NOT NULL
    AND lc.cep = pc.cep AND lc.numero::text = pc.numero::text
),
vendas_validas_a AS (
  SELECT vc.*
  FROM vendas_candidatos_a vc
  CROSS JOIN cfg
  WHERE vc.data_venda_efetiva IS NOT NULL
    AND vc.data_venda_efetiva::date >= vc.lead_created_at::date
    AND vc.data_venda_efetiva::date >= cfg.start_a
    AND vc.data_venda_efetiva::date <= cfg.end_a
),
venda_canonica_a AS (
  SELECT DISTINCT ON (lead_key) lead_key, codigoproposta, status, data_venda_efetiva, match_rank
  FROM vendas_validas_a
  ORDER BY lead_key,
    CASE WHEN status IN ('LIBERADA', 'LIBERADO') THEN 0 ELSE 1 END,
    match_rank ASC, data_venda_efetiva DESC NULLS LAST, codigoproposta DESC NULLS LAST
),
vendas_flags_a AS (
  SELECT lead_key,
    BOOL_OR(status IS NOT NULL AND status NOT ILIKE '%CANCEL%') AS tem_venda,
    BOOL_OR(status IN ('LIBERADA', 'LIBERADO')) AS tem_liberada,
    BOOL_OR(status IS NOT NULL AND status ILIKE '%CANCEL%') AS tem_cancelada
  FROM vendas_validas_a GROUP BY lead_key
),

clientes_lex_periodo_a_chat AS (
  SELECT l.lead_key,
    EXISTS (
      SELECT 1 FROM leads.chat_messages cm
      WHERE cm.channel_id = l.ws_channel_id
        AND cm.id_lex IS NOT NULL
        AND (
          (cm.content IS NOT NULL AND cm.content NOT IN (
            'Lead entrou no chat', 'Lead saiu do chat',
            'Consultor entrou no chat', 'Consultor saiu no chat'
          ))
          OR cm.attachment_url IS NOT NULL
        )
      LIMIT 1
    ) AS lex_interagiu
  FROM leads_canonical_a l
  WHERE l.cohorte = 'lex' AND l.ws_channel_id IS NOT NULL
),

-- PERÍODO B
-- ═══════════════════════════════════════════════════════════════════════════
leads_base_b AS (
  SELECT
    'cliente:' || c.id::text AS lead_key,
    c.created_at,
    c.ws_channel_id,
    c.origem,
    NULLIF(LOWER(TRIM(c.email)), '') AS email_norm,
    NULLIF(f_str_numero(c.telefone), '') AS telefone_norm,
    NULLIF(f_str_numero(c.cpfcnpj), '') AS cpf_norm,
    CASE WHEN c.cep IS NOT NULL AND c.numero IS NOT NULL
         THEN c.cep::text || '#' || c.numero::text ELSE NULL END AS cep_num_key,
    c.cep, c.numero
  FROM leads.clientes c
  CROSS JOIN cfg
  WHERE c.created_at >= cfg.start_b
    AND c.created_at < cfg.end_b + interval '1 day'
    AND c.origem IS DISTINCT FROM 'coonecta'

  UNION ALL

  SELECT
    'contato:' || ct.id::text,
    ct.created_at,
    NULL::text AS ws_channel_id,
    'LP'::varchar(250) AS origem,
    NULLIF(LOWER(TRIM(ct.email)), '') AS email_norm,
    NULLIF(f_str_numero(ct.telefone), '') AS telefone_norm,
    NULL::text AS cpf_norm,
    NULL::text AS cep_num_key,
    NULL::text AS cep,
    NULL::text AS numero
  FROM leads.clientes_contatos ct
  CROSS JOIN cfg
  WHERE (
      NULLIF(LOWER(TRIM(ct.email)), '') IS NOT NULL
      OR NULLIF(f_str_numero(ct.telefone), '') IS NOT NULL
    )
    AND ct.created_at >= cfg.start_b
    AND ct.created_at < cfg.end_b + interval '1 day'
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
leads_coorte_b AS (
  SELECT lb.*,
    CASE WHEN lb.ws_channel_id IS NOT NULL OR COALESCE(lb.origem, 'LP') <> 'LP' THEN 'lex' ELSE 'self_sale' END AS cohorte,
    COALESCE(lb.email_norm, lb.telefone_norm) AS lead_dedup_key
  FROM leads_base_b lb
),
leads_total_por_coorte_b AS (
  SELECT cohorte, COUNT(*)::int AS total_leads
  FROM leads_coorte_b GROUP BY cohorte
),
leads_canonical_b AS (
  (
    SELECT DISTINCT ON (lb.lead_dedup_key) lb.*
    FROM leads_coorte_b lb
    WHERE lb.lead_dedup_key IS NOT NULL
    ORDER BY lb.lead_dedup_key, lb.created_at DESC, lb.lead_key DESC
  )
  UNION ALL
  ( SELECT lb.* FROM leads_coorte_b lb WHERE lb.lead_dedup_key IS NULL )
),
leads_email_dedup_b AS (
  SELECT * FROM leads_canonical_b WHERE lead_dedup_key IS NOT NULL
),

propostas_match_raw_b AS (
  SELECT l.lead_key, p.id AS proposta_id, 1 AS match_rank
  FROM leads_canonical_b l
  JOIN public.propostas p ON l.cpf_norm IS NOT NULL
   AND l.cpf_norm = NULLIF(f_str_numero(p.dados_cliente->>'cpfCnpj'), '')
  UNION ALL
  SELECT l.lead_key, p.id, 1
  FROM leads_canonical_b l
  JOIN public.propostas p ON l.cpf_norm IS NOT NULL
   AND l.cpf_norm = NULLIF(f_str_numero(p.cliente_complemento->>'cpfCnpj'), '')
  UNION ALL
  SELECT l.lead_key, p.id, 2
  FROM leads_canonical_b l
  JOIN public.propostas p ON l.cep_num_key IS NOT NULL
   AND p.cep IS NOT NULL AND p.numero IS NOT NULL
   AND l.cep_num_key = (p.cep::text || '#' || p.numero::text)
  UNION ALL
  SELECT l.lead_key, p.id, 3
  FROM leads_canonical_b l
  JOIN public.propostas p ON l.email_norm IS NOT NULL
   AND l.email_norm = NULLIF(LOWER(TRIM(COALESCE(
         p.dados_cliente->>'email', p.dados_cliente->>'Email', p.cliente_complemento->>'email'
       ))), '')
),
propostas_validas_b AS (
  SELECT pmr.lead_key, pmr.proposta_id, pmr.match_rank
  FROM propostas_match_raw_b pmr
  JOIN leads_canonical_b lc ON lc.lead_key = pmr.lead_key
  JOIN public.propostas p ON p.id = pmr.proposta_id
  CROSS JOIN cfg
  WHERE p.created_at >= lc.created_at
    AND p.created_at::date >= cfg.start_b
    AND p.created_at::date <= cfg.end_b
),
propostas_pares_b AS (
  SELECT DISTINCT ON (lead_key, proposta_id) lead_key, proposta_id, match_rank
  FROM propostas_validas_b
  ORDER BY lead_key, proposta_id, match_rank ASC
),
propostas_por_lead_b AS (
  SELECT lead_key, COUNT(DISTINCT proposta_id)::int AS total_propostas
  FROM propostas_pares_b GROUP BY lead_key
),

public_clientes_candidatos_b AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         pc.codigoproposta, 1 AS match_rank
  FROM leads_canonical_b lc
  JOIN public.clientes pc ON lc.cpf_norm IS NOT NULL
   AND lc.cpf_norm = NULLIF(f_str_numero(pc.cpfcnpj), '')
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.codigoproposta, 2
  FROM leads_canonical_b lc
  JOIN public.clientes pc ON lc.cep_num_key IS NOT NULL
   AND pc.cep IS NOT NULL AND pc.numero IS NOT NULL
   AND lc.cep_num_key = (pc.cep::text || '#' || pc.numero::text)
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.codigoproposta, 3
  FROM leads_canonical_b lc
  JOIN public.clientes pc ON lc.email_norm IS NOT NULL
   AND NULLIF(LOWER(TRIM(pc.email)), '') IS NOT NULL
   AND lc.email_norm = NULLIF(LOWER(TRIM(pc.email)), '')
),

vendas_candidatos_b AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         v.codigoproposta, v.status, p.datavenda AS data_venda_efetiva, 1 AS match_rank
  FROM leads_canonical_b lc
  JOIN public.vendas v ON lc.cpf_norm IS NOT NULL AND v.cpfcnpj IS NOT NULL
   AND lc.cpf_norm = NULLIF(f_str_numero(v.cpfcnpj), '')
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  UNION ALL
  SELECT lc.lead_key, lc.created_at, v.codigoproposta, v.status, p.datavenda, pcc.match_rank
  FROM leads_canonical_b lc
  JOIN public_clientes_candidatos_b pcc ON pcc.lead_key = lc.lead_key
  JOIN public.vendas v ON pcc.codigoproposta IS NOT NULL AND v.codigoproposta = pcc.codigoproposta
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  UNION ALL
  SELECT lc.lead_key, lc.created_at, v.codigoproposta, v.status, p.datavenda, 2
  FROM leads_canonical_b lc
  JOIN public.vendas v ON v.codigoproposta IS NOT NULL
  JOIN public.clientes pc ON pc.codigoproposta = v.codigoproposta
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  WHERE lc.cep IS NOT NULL AND lc.numero IS NOT NULL
    AND pc.cep IS NOT NULL AND pc.numero IS NOT NULL
    AND lc.cep = pc.cep AND lc.numero::text = pc.numero::text
),
vendas_validas_b AS (
  SELECT vc.*
  FROM vendas_candidatos_b vc
  CROSS JOIN cfg
  WHERE vc.data_venda_efetiva IS NOT NULL
    AND vc.data_venda_efetiva::date >= vc.lead_created_at::date
    AND vc.data_venda_efetiva::date >= cfg.start_b
    AND vc.data_venda_efetiva::date <= cfg.end_b
),
venda_canonica_b AS (
  SELECT DISTINCT ON (lead_key) lead_key, codigoproposta, status, data_venda_efetiva, match_rank
  FROM vendas_validas_b
  ORDER BY lead_key,
    CASE WHEN status IN ('LIBERADA', 'LIBERADO') THEN 0 ELSE 1 END,
    match_rank ASC, data_venda_efetiva DESC NULLS LAST, codigoproposta DESC NULLS LAST
),
vendas_flags_b AS (
  SELECT lead_key,
    BOOL_OR(status IS NOT NULL AND status NOT ILIKE '%CANCEL%') AS tem_venda,
    BOOL_OR(status IN ('LIBERADA', 'LIBERADO')) AS tem_liberada,
    BOOL_OR(status IS NOT NULL AND status ILIKE '%CANCEL%') AS tem_cancelada
  FROM vendas_validas_b GROUP BY lead_key
),

clientes_lex_periodo_a_chat AS (
  SELECT l.lead_key,
    EXISTS (
      SELECT 1 FROM leads.chat_messages cm
      WHERE cm.channel_id = l.ws_channel_id
        AND cm.id_lex IS NOT NULL
        AND (
          (cm.content IS NOT NULL AND cm.content NOT IN (
            'Lead entrou no chat', 'Lead saiu do chat',
            'Consultor entrou no chat', 'Consultor saiu no chat'
          ))
          OR cm.attachment_url IS NOT NULL
        )
      LIMIT 1
    ) AS lex_interagiu
  FROM leads_canonical_b l
  WHERE l.cohorte = 'lex' AND l.ws_channel_id IS NOT NULL
),

-- ═══════════════════════════════════════════════════════════════════════════
-- DIA ATUAL
-- ═══════════════════════════════════════════════════════════════════════════
leads_base_dia AS (
  SELECT
    'cliente:' || c.id::text AS lead_key,
    c.created_at,
    c.ws_channel_id,
    c.origem,
    NULLIF(LOWER(TRIM(c.email)), '') AS email_norm,
    NULLIF(f_str_numero(c.telefone), '') AS telefone_norm,
    NULLIF(f_str_numero(c.cpfcnpj), '') AS cpf_norm,
    CASE WHEN c.cep IS NOT NULL AND c.numero IS NOT NULL
         THEN c.cep::text || '#' || c.numero::text ELSE NULL END AS cep_num_key,
    c.cep, c.numero
  FROM leads.clientes c
  CROSS JOIN params p
  WHERE c.created_at >= p.dia_ini
    AND c.created_at < p.dia_fim
    AND c.origem IS DISTINCT FROM 'coonecta'

  UNION ALL

  SELECT
    'contato:' || ct.id::text,
    ct.created_at,
    NULL::text AS ws_channel_id,
    'LP'::varchar(250) AS origem,
    NULLIF(LOWER(TRIM(ct.email)), '') AS email_norm,
    NULLIF(f_str_numero(ct.telefone), '') AS telefone_norm,
    NULL::text AS cpf_norm,
    NULL::text AS cep_num_key,
    NULL::text AS cep,
    NULL::text AS numero
  FROM leads.clientes_contatos ct
  CROSS JOIN params p
  WHERE (
      NULLIF(LOWER(TRIM(ct.email)), '') IS NOT NULL
      OR NULLIF(f_str_numero(ct.telefone), '') IS NOT NULL
    )
    AND ct.created_at >= p.dia_ini
    AND ct.created_at < p.dia_fim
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
leads_coorte_dia AS (
  SELECT lb.*,
    CASE WHEN lb.ws_channel_id IS NOT NULL OR COALESCE(lb.origem, 'LP') <> 'LP' THEN 'lex' ELSE 'self_sale' END AS cohorte,
    COALESCE(lb.email_norm, lb.telefone_norm) AS lead_dedup_key
  FROM leads_base_dia lb
),
leads_total_por_coorte_dia AS (
  SELECT cohorte, COUNT(*)::int AS total_leads
  FROM leads_coorte_dia GROUP BY cohorte
),
leads_canonical_dia AS (
  (
    SELECT DISTINCT ON (lb.lead_dedup_key) lb.*
    FROM leads_coorte_dia lb
    WHERE lb.lead_dedup_key IS NOT NULL
    ORDER BY lb.lead_dedup_key, lb.created_at DESC, lb.lead_key DESC
  )
  UNION ALL
  ( SELECT lb.* FROM leads_coorte_dia lb WHERE lb.lead_dedup_key IS NULL )
),
leads_email_dedup_dia AS (
  SELECT * FROM leads_canonical_dia WHERE lead_dedup_key IS NOT NULL
),

propostas_match_raw_dia AS (
  SELECT l.lead_key, p.id AS proposta_id, 1 AS match_rank FROM leads_canonical_dia l
  JOIN public.propostas p ON l.cpf_norm IS NOT NULL AND l.cpf_norm = NULLIF(f_str_numero(p.dados_cliente->>'cpfCnpj'), '')
  UNION ALL SELECT l.lead_key, p.id, 1 FROM leads_canonical_dia l
  JOIN public.propostas p ON l.cpf_norm IS NOT NULL AND l.cpf_norm = NULLIF(f_str_numero(p.cliente_complemento->>'cpfCnpj'), '')
  UNION ALL SELECT l.lead_key, p.id, 2 FROM leads_canonical_dia l
  JOIN public.propostas p ON l.cep_num_key IS NOT NULL AND p.cep IS NOT NULL AND p.numero IS NOT NULL
   AND l.cep_num_key = (p.cep::text || '#' || p.numero::text)
  UNION ALL SELECT l.lead_key, p.id, 3 FROM leads_canonical_dia l
  JOIN public.propostas p ON l.email_norm IS NOT NULL AND l.email_norm = NULLIF(LOWER(TRIM(COALESCE(
    p.dados_cliente->>'email', p.dados_cliente->>'Email', p.cliente_complemento->>'email'))), '')
),
propostas_validas_dia AS (
  SELECT pmr.* FROM propostas_match_raw_dia pmr
  JOIN leads_canonical_dia lc ON lc.lead_key = pmr.lead_key
  JOIN public.propostas p ON p.id = pmr.proposta_id
  WHERE p.created_at >= lc.created_at AND p.created_at::date = CURRENT_DATE
),
propostas_pares_dia AS (
  SELECT DISTINCT ON (lead_key, proposta_id) lead_key, proposta_id, match_rank
  FROM propostas_validas_dia ORDER BY lead_key, proposta_id, match_rank ASC
),
propostas_por_lead_dia AS (
  SELECT lead_key, COUNT(DISTINCT proposta_id)::int AS total_propostas
  FROM propostas_pares_dia GROUP BY lead_key
),
public_clientes_candidatos_dia AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at, pc.codigoproposta, 1 AS match_rank
  FROM leads_canonical_dia lc JOIN public.clientes pc ON lc.cpf_norm IS NOT NULL
   AND lc.cpf_norm = NULLIF(f_str_numero(pc.cpfcnpj), '')
  UNION ALL SELECT lc.lead_key, lc.created_at, pc.codigoproposta, 2 FROM leads_canonical_dia lc
  JOIN public.clientes pc ON lc.cep_num_key IS NOT NULL AND pc.cep IS NOT NULL AND pc.numero IS NOT NULL
   AND lc.cep_num_key = (pc.cep::text || '#' || pc.numero::text)
  UNION ALL SELECT lc.lead_key, lc.created_at, pc.codigoproposta, 3 FROM leads_canonical_dia lc
  JOIN public.clientes pc ON lc.email_norm IS NOT NULL AND NULLIF(LOWER(TRIM(pc.email)), '') IS NOT NULL
   AND lc.email_norm = NULLIF(LOWER(TRIM(pc.email)), '')
),
vendas_candidatos_dia AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at, v.codigoproposta, v.status, p.datavenda AS data_venda_efetiva, 1 AS match_rank
  FROM leads_canonical_dia lc JOIN public.vendas v ON lc.cpf_norm IS NOT NULL AND v.cpfcnpj IS NOT NULL
   AND lc.cpf_norm = NULLIF(f_str_numero(v.cpfcnpj), '')
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  UNION ALL SELECT lc.lead_key, lc.created_at, v.codigoproposta, v.status, p.datavenda, pcc.match_rank
  FROM leads_canonical_dia lc JOIN public_clientes_candidatos_dia pcc ON pcc.lead_key = lc.lead_key
  JOIN public.vendas v ON v.codigoproposta = pcc.codigoproposta
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  UNION ALL SELECT lc.lead_key, lc.created_at, v.codigoproposta, v.status, p.datavenda, 2
  FROM leads_canonical_dia lc JOIN public.vendas v ON v.codigoproposta IS NOT NULL
  JOIN public.clientes pc ON pc.codigoproposta = v.codigoproposta
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  WHERE lc.cep IS NOT NULL AND lc.numero IS NOT NULL AND pc.cep IS NOT NULL AND pc.numero IS NOT NULL
    AND lc.cep = pc.cep AND lc.numero::text = pc.numero::text
),
vendas_validas_dia AS (
  SELECT * FROM vendas_candidatos_dia vc
  WHERE vc.data_venda_efetiva IS NOT NULL
    AND vc.data_venda_efetiva::date >= vc.lead_created_at::date
    AND vc.data_venda_efetiva::date = CURRENT_DATE
),
vendas_flags_dia AS (
  SELECT lead_key,
    BOOL_OR(status IS NOT NULL AND status NOT ILIKE '%CANCEL%') AS tem_venda,
    BOOL_OR(status IN ('LIBERADA', 'LIBERADO')) AS tem_liberada,
    BOOL_OR(status IS NOT NULL AND status ILIKE '%CANCEL%') AS tem_cancelada
  FROM vendas_validas_dia GROUP BY lead_key
),
clientes_lex_periodo_dia_chat AS (
  SELECT l.lead_key,
    EXISTS (
      SELECT 1 FROM leads.chat_messages cm WHERE cm.channel_id = l.ws_channel_id
        AND cm.id_lex IS NOT NULL
        AND ((cm.content IS NOT NULL AND cm.content NOT IN (
          'Lead entrou no chat','Lead saiu do chat','Consultor entrou no chat','Consultor saiu no chat'))
          OR cm.attachment_url IS NOT NULL) LIMIT 1
    ) AS lex_interagiu
  FROM leads_canonical_dia l WHERE l.cohorte = 'lex' AND l.ws_channel_id IS NOT NULL
),

debug AS (
  SELECT
    c.start_a,
    c.end_a,
    (SELECT COUNT(*)::int FROM leads_base_a) AS leads_base_a,
    (SELECT COUNT(*)::int FROM leads_canonical_a) AS leads_canonical_a,
    (SELECT MIN(created_at) FROM leads_base_a) AS min_lead_at,
    (SELECT MAX(created_at) FROM leads_base_a) AS max_lead_at,
    current_setting('TIMEZONE') AS session_tz
  FROM cfg c
)

-- ─── JSON (igual Node-RED) ──────────────────────────────────────────────────
SELECT json_build_object(
  'debug', (SELECT row_to_json(d) FROM debug d),
  'periodoA', json_build_object(
    'self_sale', json_build_object(
      'total_leads', COALESCE((SELECT total_leads FROM leads_total_por_coorte_a WHERE cohorte='self_sale'), 0),
      'leads_unicos', (SELECT COUNT(*)::int FROM leads_email_dedup_a WHERE cohorte='self_sale'),
      'propostas_geradas', (SELECT COUNT(*)::int FROM leads_canonical_a l JOIN propostas_por_lead_a p ON p.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND p.total_propostas>0),
      'vendas_realizadas', (SELECT COUNT(*)::int FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_venda IS TRUE),
      'vendas_liberadas', (SELECT COUNT(*)::int FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_liberada IS TRUE),
      'vendas_canceladas', (SELECT COUNT(*)::int FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_cancelada IS TRUE)
    ),
    'by_lex', json_build_object(
      'total_leads', COALESCE((SELECT total_leads FROM leads_total_por_coorte_a WHERE cohorte='lex'), 0),
      'leads_unicos', (SELECT COUNT(*)::int FROM leads_email_dedup_a WHERE cohorte='lex'),
      'propostas_geradas', (SELECT COUNT(*)::int FROM leads_canonical_a l JOIN propostas_por_lead_a p ON p.lead_key=l.lead_key WHERE l.cohorte='lex' AND p.total_propostas>0),
      'vendas_realizadas', (SELECT COUNT(*)::int FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_venda IS TRUE),
      'vendas_liberadas', (SELECT COUNT(*)::int FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_liberada IS TRUE),
      'vendas_canceladas', (SELECT COUNT(*)::int FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_cancelada IS TRUE)
    )
  ),
  'periodoB', (
    SELECT CASE
      WHEN cfg.start_b IS NOT NULL AND cfg.end_b IS NOT NULL THEN json_build_object(
        'self_sale', json_build_object(
          'total_leads', COALESCE((SELECT total_leads FROM leads_total_por_coorte_b WHERE cohorte='self_sale'), 0),
          'leads_unicos', (SELECT COUNT(*)::int FROM leads_email_dedup_b WHERE cohorte='self_sale'),
          'propostas_geradas', (SELECT COUNT(*)::int FROM leads_canonical_b l JOIN propostas_por_lead_b p ON p.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND p.total_propostas>0),
          'vendas_realizadas', (SELECT COUNT(*)::int FROM leads_canonical_b l JOIN vendas_flags_b v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_venda IS TRUE),
          'vendas_liberadas', (SELECT COUNT(*)::int FROM leads_canonical_b l JOIN vendas_flags_b v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_liberada IS TRUE),
          'vendas_canceladas', (SELECT COUNT(*)::int FROM leads_canonical_b l JOIN vendas_flags_b v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_cancelada IS TRUE)
        ),
        'by_lex', json_build_object(
          'total_leads', COALESCE((SELECT total_leads FROM leads_total_por_coorte_b WHERE cohorte='lex'), 0),
          'leads_unicos', (SELECT COUNT(*)::int FROM leads_email_dedup_b WHERE cohorte='lex'),
          'propostas_geradas', (SELECT COUNT(*)::int FROM leads_canonical_b l JOIN propostas_por_lead_b p ON p.lead_key=l.lead_key WHERE l.cohorte='lex' AND p.total_propostas>0),
          'vendas_realizadas', (SELECT COUNT(*)::int FROM leads_canonical_b l JOIN vendas_flags_b v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_venda IS TRUE),
          'vendas_liberadas', (SELECT COUNT(*)::int FROM leads_canonical_b l JOIN vendas_flags_b v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_liberada IS TRUE),
          'vendas_canceladas', (SELECT COUNT(*)::int FROM leads_canonical_b l JOIN vendas_flags_b v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_cancelada IS TRUE)
        )
      )
      ELSE NULL::json
    END FROM cfg
  ),
  'numerosDia', json_build_object(
    'self_sale', json_build_object(
      'total_leads', COALESCE((SELECT total_leads FROM leads_total_por_coorte_dia WHERE cohorte='self_sale'), 0),
      'leads_unicos', (SELECT COUNT(*) FROM leads_email_dedup_dia WHERE cohorte='self_sale'),
      'propostas_geradas', (SELECT COUNT(*) FROM leads_canonical_dia l JOIN propostas_por_lead_dia p ON p.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND p.total_propostas>0),
      'vendas_realizadas', (SELECT COUNT(*) FROM leads_canonical_dia l JOIN vendas_flags_dia v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_venda),
      'vendas_liberadas', (SELECT COUNT(*) FROM leads_canonical_dia l JOIN vendas_flags_dia v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_liberada),
      'vendas_canceladas', (SELECT COUNT(*) FROM leads_canonical_dia l JOIN vendas_flags_dia v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_cancelada)
    ),
    'by_lex', json_build_object(
      'total_leads', COALESCE((SELECT total_leads FROM leads_total_por_coorte_dia WHERE cohorte='lex'), 0),
      'leads_unicos', (SELECT COUNT(*) FROM leads_email_dedup_dia WHERE cohorte='lex'),
      'propostas_geradas', (SELECT COUNT(*) FROM leads_canonical_dia l JOIN propostas_por_lead_dia p ON p.lead_key=l.lead_key WHERE l.cohorte='lex' AND p.total_propostas>0),
      'vendas_realizadas', (SELECT COUNT(*) FROM leads_canonical_dia l JOIN vendas_flags_dia v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_venda),
      'vendas_liberadas', (SELECT COUNT(*) FROM leads_canonical_dia l JOIN vendas_flags_dia v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_liberada),
      'vendas_canceladas', (SELECT COUNT(*) FROM leads_canonical_dia l JOIN vendas_flags_dia v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_cancelada)
    )
  ),
  'atendimento', json_build_object(
    'sem_atendimento', (SELECT COUNT(*) FROM leads_atendimento WHERE tem_lex=false AND is_online_atual=true),
    'em_atendimento', (SELECT COUNT(*) FROM leads_atendimento WHERE tem_lex=true AND is_online_atual=true),
    'encerrado_sem_atendimento_periodo', (SELECT COUNT(*)::int FROM clientes_lex_periodo_a_chat WHERE lex_interagiu IS NOT TRUE),
    'atendidos_periodo', (SELECT COUNT(*)::int FROM clientes_lex_periodo_a_chat WHERE lex_interagiu IS TRUE),
    'atendidos_periodo_com_proposta', (
      SELECT COUNT(*)::int FROM clientes_lex_periodo_a_chat c
      JOIN propostas_por_lead_a p ON p.lead_key=c.lead_key WHERE c.lex_interagiu AND p.total_propostas>0),
    'atendidos_periodo_com_venda', (
      SELECT COUNT(*)::int FROM clientes_lex_periodo_a_chat c
      JOIN vendas_flags_a v ON v.lead_key=c.lead_key WHERE c.lex_interagiu AND v.tem_venda),
    'atendidos_periodo_com_venda_liberada', (
      SELECT COUNT(*)::int FROM clientes_lex_periodo_a_chat c
      JOIN vendas_flags_a v ON v.lead_key=c.lead_key WHERE c.lex_interagiu AND v.tem_liberada),
    'encerrado_sem_atendimento_periodo_dia', (SELECT COUNT(*)::int FROM clientes_lex_periodo_dia_chat WHERE lex_interagiu IS NOT TRUE),
    'atendidos_periodo_dia', (SELECT COUNT(*)::int FROM clientes_lex_periodo_dia_chat WHERE lex_interagiu IS TRUE),
    'atendidos_periodo_dia_com_proposta', (
      SELECT COUNT(*)::int FROM clientes_lex_periodo_dia_chat c JOIN propostas_por_lead_dia p ON p.lead_key=c.lead_key WHERE c.lex_interagiu AND p.total_propostas>0),
    'atendidos_periodo_dia_com_venda', (
      SELECT COUNT(*)::int FROM clientes_lex_periodo_dia_chat c JOIN vendas_flags_dia v ON v.lead_key=c.lead_key WHERE c.lex_interagiu AND v.tem_venda),
    'atendidos_periodo_dia_com_venda_liberada', (
      SELECT COUNT(*)::int FROM clientes_lex_periodo_dia_chat c JOIN vendas_flags_dia v ON v.lead_key=c.lead_key WHERE c.lex_interagiu AND v.tem_liberada)
  ),
  'cfg', (SELECT json_build_object(
    'start_a', start_a, 'end_a', end_a, 'start_b', start_b, 'end_b', end_b
  ) FROM cfg)
) AS content;


-- =============================================================================
-- RESUMO LEGÍVEL — período A (descomente e execute separado se preferir)
-- Reutilize as CTEs acima ou rode após o bloco principal na mesma sessão.
-- =============================================================================
/*
SELECT
  cohorte,
  total_leads,
  leads_unicos,
  propostas_geradas,
  vendas_realizadas,
  vendas_liberadas,
  vendas_canceladas
FROM (
  SELECT 'self_sale' AS cohorte,
    COALESCE((SELECT total_leads FROM leads_total_por_coorte_a WHERE cohorte='self_sale'), 0) AS total_leads,
    (SELECT COUNT(*) FROM leads_email_dedup_a WHERE cohorte='self_sale') AS leads_unicos,
    (SELECT COUNT(*) FROM leads_canonical_a l JOIN propostas_por_lead_a p ON p.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND p.total_propostas>0) AS propostas_geradas,
    (SELECT COUNT(*) FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_venda) AS vendas_realizadas,
    (SELECT COUNT(*) FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_liberada) AS vendas_liberadas,
    (SELECT COUNT(*) FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='self_sale' AND v.tem_cancelada) AS vendas_canceladas
  UNION ALL
  SELECT 'by_lex',
    COALESCE((SELECT total_leads FROM leads_total_por_coorte_a WHERE cohorte='lex'), 0),
    (SELECT COUNT(*) FROM leads_email_dedup_a WHERE cohorte='lex'),
    (SELECT COUNT(*) FROM leads_canonical_a l JOIN propostas_por_lead_a p ON p.lead_key=l.lead_key WHERE l.cohorte='lex' AND p.total_propostas>0),
    (SELECT COUNT(*) FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_venda),
    (SELECT COUNT(*) FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_liberada),
    (SELECT COUNT(*) FROM leads_canonical_a l JOIN vendas_flags_a v ON v.lead_key=l.lead_key WHERE l.cohorte='lex' AND v.tem_cancelada)
) t
ORDER BY cohorte;

-- Total vendas_liberadas (self_sale + by_lex):
-- SELECT SUM(vendas_liberadas) FROM (...);
*/


-- =============================================================================
-- AUDITORIA — leads com venda LIBERADA no período A (query independente)
-- Ajuste cfg no topo deste bloco se executar sozinho.
-- =============================================================================
/*
WITH cfg AS (
  SELECT DATE '2025-06-01' AS start_a, DATE '2025-06-30' AS end_a
),
-- ... (cole CTEs leads_canonical_a, vendas_validas_a, venda_canonica_a)
SELECT
  l.lead_key,
  l.email_norm,
  l.cpf_norm,
  l.cep_num_key,
  l.cohorte,
  l.created_at AS lead_created_at,
  vc.codigoproposta,
  vc.status,
  vc.data_venda_efetiva,
  vc.match_rank
FROM leads_canonical_a l
JOIN venda_canonica_a vc ON vc.lead_key = l.lead_key
WHERE vc.status IN ('LIBERADA', 'LIBERADO')
ORDER BY vc.data_venda_efetiva, l.lead_key;
*/
