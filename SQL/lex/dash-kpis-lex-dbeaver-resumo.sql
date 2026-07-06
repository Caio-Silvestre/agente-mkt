-- =============================================================================
-- Dashboard KPIs — Lead Lex v2 — RESUMO TABELA (DBeaver)
-- Período A: 2026-06-01 a 2026-06-30 | Fonte: NodeRED/kpi-lead-lex.js
-- =============================================================================

WITH
kpi AS (
WITH
canais_lex AS (
  SELECT DISTINCT cl.ws_channel_id AS channel_id
  FROM leads.consultores_lex cl
  WHERE cl.ws_channel_id IS NOT NULL
),
canais_realtime AS (
  SELECT
    cm.channel_id,
    BOOL_OR(cm.token_cliente IS NOT NULL) AS tem_cliente,
    BOOL_OR(
      cm.id_lex IS NOT NULL
      AND (
        (cm.content IS NOT NULL AND cm.content NOT IN ('Lead entrou no chat', 'Lead saiu do chat', 'Consultor entrou no chat', 'Consultor saiu no chat'))
        OR cm.attachment_url IS NOT NULL
      )
    ) AS tem_lex,
    (ARRAY_AGG(cm.is_online ORDER BY cm.created_at DESC, cm.id DESC))[1] AS is_online_atual
  FROM leads.chat_messages cm
  INNER JOIN canais_lex cx ON cx.channel_id = cm.channel_id
  WHERE cm.channel_id IS NOT NULL
  GROUP BY cm.channel_id
),
leads_atendimento AS (
  SELECT *
  FROM canais_realtime
  WHERE tem_cliente = true
)
,base_a AS (
  SELECT DISTINCT ON (COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
))
    cl.*
  FROM leads.consultores_lex cl
  WHERE COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) IS NOT NULL
  
    AND cl.created_at::date >= to_date('2026-06-01', 'YYYY-MM-DD')
    AND cl.created_at::date <= to_date('2026-06-30', 'YYYY-MM-DD')
  ORDER BY COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
), cl.created_at DESC, cl.id DESC
),
base_a_enriched AS (
  SELECT
    COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) AS lead_dedup_key,
    cl.created_at::date AS lead_created_at,
    u.id AS user_id,
    u.codigo AS user_codigo,
    u.superior_imediato AS user_superior_imediato,
    COALESCE(cl.download_app, false) AS download_app
  FROM base_a cl
  
LEFT JOIN LATERAL (
  SELECT u.id, u.codigo, u.superior_imediato, u.datacadastro
  FROM public.users u
  WHERE (
    (cl.email IS NOT NULL AND lower(u.email) = lower(cl.email))
    OR (
      cl.branchio_code IS NOT NULL
      AND u.branchio_code IS NOT NULL
      AND cl.branchio_code = u.branchio_code
    )
  )
  
    AND (u.datacadastro)::date >= to_date('2026-06-01', 'YYYY-MM-DD')
    AND (u.datacadastro)::date <= to_date('2026-06-30', 'YYYY-MM-DD')
  ORDER BY u.id
  LIMIT 1
) u ON true
),
leads_pool_a AS (
  SELECT DISTINCT ON (COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
))
    cl.*
  FROM leads.consultores_lex cl
  WHERE COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) IS NOT NULL
  
    AND cl.created_at::date >= to_date('2025-09-01', 'YYYY-MM-DD')
    AND cl.created_at::date <= to_date('2026-06-30', 'YYYY-MM-DD')
  ORDER BY COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
), cl.created_at DESC, cl.id DESC
),
leads_pool_a_enriched AS (
  SELECT
    COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) AS lead_dedup_key,
    cl.created_at::date AS lead_created_at,
    u.id AS user_id,
    u.codigo AS user_codigo
  FROM leads_pool_a cl
  
LEFT JOIN LATERAL (
  SELECT u.id, u.codigo, u.superior_imediato, u.datacadastro
  FROM public.users u
  WHERE (
    (cl.email IS NOT NULL AND lower(u.email) = lower(cl.email))
    OR (
      cl.branchio_code IS NOT NULL
      AND u.branchio_code IS NOT NULL
      AND cl.branchio_code = u.branchio_code
    )
  )
  
    AND u.datacadastro::date >= to_date('2025-09-01', 'YYYY-MM-DD')
    AND u.datacadastro::date <= to_date('2026-06-30', 'YYYY-MM-DD')
  ORDER BY u.id
  LIMIT 1
) u ON true
),

vendas_periodo_a AS (
  SELECT
    v.codigoproposta,
    v.status,
    v.codigovendedor,
    p.datavenda AS data_venda_efetiva
  FROM public.vendas v
  INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  WHERE v.codigoproposta IS NOT NULL
    AND p.datavenda IS NOT NULL
    
    AND p.datavenda::date >= to_date('2026-06-01', 'YYYY-MM-DD')
    AND p.datavenda::date <= to_date('2026-06-30', 'YYYY-MM-DD')
),base_dia AS (
  SELECT DISTINCT ON (COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
))
    cl.*
  FROM leads.consultores_lex cl
  WHERE COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) IS NOT NULL
  
  AND cl.created_at::date = CURRENT_DATE
  ORDER BY COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
), cl.created_at DESC, cl.id DESC
),
base_dia_enriched AS (
  SELECT
    COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) AS lead_dedup_key,
    cl.created_at::date AS lead_created_at,
    u.id AS user_id,
    u.codigo AS user_codigo,
    u.superior_imediato AS user_superior_imediato,
    COALESCE(cl.download_app, false) AS download_app
  FROM base_dia cl
  
LEFT JOIN LATERAL (
  SELECT u.id, u.codigo, u.superior_imediato, u.datacadastro
  FROM public.users u
  WHERE (
    (cl.email IS NOT NULL AND lower(u.email) = lower(cl.email))
    OR (
      cl.branchio_code IS NOT NULL
      AND u.branchio_code IS NOT NULL
      AND cl.branchio_code = u.branchio_code
    )
  )
  
  AND u.datacadastro::date = CURRENT_DATE
  ORDER BY u.id
  LIMIT 1
) u ON true
),
leads_pool_dia AS (
  SELECT DISTINCT ON (COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
))
    cl.*
  FROM leads.consultores_lex cl
  WHERE COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) IS NOT NULL
  
  AND cl.created_at::date >= to_date('2025-09-01', 'YYYY-MM-DD')
  AND cl.created_at::date <= CURRENT_DATE
  ORDER BY COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
), cl.created_at DESC, cl.id DESC
),
leads_pool_dia_enriched AS (
  SELECT
    COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) AS lead_dedup_key,
    cl.created_at::date AS lead_created_at,
    u.id AS user_id,
    u.codigo AS user_codigo
  FROM leads_pool_dia cl
  
LEFT JOIN LATERAL (
  SELECT u.id, u.codigo, u.superior_imediato, u.datacadastro
  FROM public.users u
  WHERE (
    (cl.email IS NOT NULL AND lower(u.email) = lower(cl.email))
    OR (
      cl.branchio_code IS NOT NULL
      AND u.branchio_code IS NOT NULL
      AND cl.branchio_code = u.branchio_code
    )
  )
  
  AND u.datacadastro::date >= to_date('2025-09-01', 'YYYY-MM-DD')
  AND u.datacadastro::date <= CURRENT_DATE
  ORDER BY u.id
  LIMIT 1
) u ON true
),

vendas_periodo_dia AS (
  SELECT
    v.codigoproposta,
    v.status,
    v.codigovendedor,
    p.datavenda AS data_venda_efetiva
  FROM public.vendas v
  INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  WHERE v.codigoproposta IS NOT NULL
    AND p.datavenda IS NOT NULL
    
    AND p.datavenda::date = CURRENT_DATE
)
,
leads_periodo_a_chats AS (
  SELECT DISTINCT ON (COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
))
    COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) AS lead_dedup_key,
    cl.ws_channel_id AS channel_id,
    COALESCE(cl.only_code, false) AS only_code,
    cl.created_at AS lead_created_at,
    cl.email AS lead_email,
    cl.branchio_code AS lead_branchio_code
  FROM leads.consultores_lex cl
  WHERE COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
) IS NOT NULL
    AND cl.ws_channel_id IS NOT NULL
  
    AND cl.created_at::date >= to_date('2026-06-01', 'YYYY-MM-DD')
    AND cl.created_at::date <= to_date('2026-06-30', 'YYYY-MM-DD')
  ORDER BY COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
), cl.created_at DESC, cl.id DESC
),
leads_periodo_a_chats_enriched AS (
  SELECT
    lp.lead_dedup_key,
    lp.channel_id,
    lp.only_code,
    EXISTS (
    SELECT 1
    FROM leads.chat_messages cm
    WHERE cm.channel_id = lp.channel_id
      AND cm.id_lex IS NOT NULL
      AND (
        (cm.content IS NOT NULL AND cm.content NOT IN ('Lead entrou no chat', 'Lead saiu do chat', 'Consultor entrou no chat', 'Consultor saiu no chat'))
        OR cm.attachment_url IS NOT NULL
      )
    LIMIT 1
  ) AS lex_interagiu,
    EXISTS (
    SELECT 1
    FROM leads.chat_messages cm
    WHERE cm.channel_id = lp.channel_id
      AND cm.id_lex IS NULL
      AND cm.token_cliente IS NOT NULL
      AND cm.content IS NOT NULL
      AND cm.content NOT IN ('Lead entrou no chat', 'Lead saiu do chat', 'Consultor entrou no chat', 'Consultor saiu no chat')
    LIMIT 1
  ) AS lead_falou,
    EXISTS (
      SELECT 1
      FROM public.users u
      WHERE u.datacadastro IS NOT NULL
        AND u.datacadastro::date >= lp.lead_created_at::date
        
    AND (u.datacadastro)::date >= to_date('2026-06-01', 'YYYY-MM-DD')
    AND (u.datacadastro)::date <= to_date('2026-06-30', 'YYYY-MM-DD')
        AND (
          (
            NULLIF(lower(trim(lp.lead_email)), '') IS NOT NULL
            AND lower(u.email) = NULLIF(lower(trim(lp.lead_email)), '')
          )
          OR (
            lp.lead_branchio_code IS NOT NULL
            AND u.branchio_code IS NOT NULL
            AND lp.lead_branchio_code = u.branchio_code
          )
        )
      LIMIT 1
    ) AS cadastrou
  FROM leads_periodo_a_chats lp
)

SELECT
  json_build_object(
    'periodoA', json_build_object(
  'totalLeads', (SELECT COUNT(*)::int FROM leads.consultores_lex cl WHERE 1=1 
    AND cl.created_at::date >= to_date('2026-06-01', 'YYYY-MM-DD')
    AND cl.created_at::date <= to_date('2026-06-30', 'YYYY-MM-DD')),
  'leadsUnicos', (SELECT COUNT(*)::int FROM base_a_enriched),
  'baixaramApp', (
    SELECT COUNT(*)::int FROM base_a_enriched b
    WHERE (b.download_app IS TRUE OR b.user_id IS NOT NULL)
  ),
  'cadastroRealizado', (SELECT COUNT(*)::int FROM base_a_enriched b WHERE b.user_id IS NOT NULL),
  'lexAtribuidosGestor', (
    SELECT COUNT(*)::int FROM base_a_enriched b
    WHERE b.user_id IS NOT NULL
      AND COALESCE(b.user_superior_imediato, 'Lex00000') <> 'Lex00000'
  ),
  'lexVendendo', (
    SELECT COUNT(*)::int
    FROM base_a_enriched b
    WHERE b.user_id IS NOT NULL
      AND b.user_codigo IS NOT NULL
      AND EXISTS (
    SELECT 1
    FROM public.vendas v
    INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
    WHERE v.codigovendedor = b.user_codigo
      AND p.datavenda IS NOT NULL
      AND p.datavenda::date >= b.lead_created_at
      AND v.status IS NOT NULL
      AND v.status NOT ILIKE '%CANCEL%'
    LIMIT 1
  )
  ),
  'vendasDeLeads', (
    SELECT COUNT(DISTINCT vp.codigoproposta)::int
    FROM vendas_periodo_a vp
    WHERE vp.status IS NOT NULL
      AND vp.status NOT ILIKE '%CANCEL%'
      AND EXISTS (
        SELECT 1
        FROM leads_pool_a_enriched b
        WHERE b.user_id IS NOT NULL
          AND b.user_codigo IS NOT NULL
          AND vp.codigovendedor = b.user_codigo
          AND vp.data_venda_efetiva::date >= b.lead_created_at
        LIMIT 1
      )
  )
),
    'periodoB', NULL,
    'numerosDia', json_build_object(
  'totalLeads', (SELECT COUNT(*)::int FROM leads.consultores_lex cl WHERE 1=1 
  AND cl.created_at::date = CURRENT_DATE),
  'leadsUnicos', (SELECT COUNT(*)::int FROM base_dia_enriched),
  'baixaramApp', (
    SELECT COUNT(*)::int FROM base_dia_enriched b
    WHERE (b.download_app IS TRUE OR b.user_id IS NOT NULL)
  ),
  'cadastroRealizado', (SELECT COUNT(*)::int FROM base_dia_enriched b WHERE b.user_id IS NOT NULL),
  'lexAtribuidosGestor', (
    SELECT COUNT(*)::int FROM base_dia_enriched b
    WHERE b.user_id IS NOT NULL
      AND COALESCE(b.user_superior_imediato, 'Lex00000') <> 'Lex00000'
  ),
  'lexVendendo', (
    SELECT COUNT(*)::int
    FROM base_dia_enriched b
    WHERE b.user_id IS NOT NULL
      AND b.user_codigo IS NOT NULL
      AND EXISTS (
    SELECT 1
    FROM public.vendas v
    INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
    WHERE v.codigovendedor = b.user_codigo
      AND p.datavenda IS NOT NULL
      AND p.datavenda::date >= b.lead_created_at
      AND v.status IS NOT NULL
      AND v.status NOT ILIKE '%CANCEL%'
    LIMIT 1
  )
  ),
  'vendasDeLeads', (
    SELECT COUNT(DISTINCT vp.codigoproposta)::int
    FROM vendas_periodo_dia vp
    WHERE vp.status IS NOT NULL
      AND vp.status NOT ILIKE '%CANCEL%'
      AND EXISTS (
        SELECT 1
        FROM leads_pool_dia_enriched b
        WHERE b.user_id IS NOT NULL
          AND b.user_codigo IS NOT NULL
          AND vp.codigovendedor = b.user_codigo
          AND vp.data_venda_efetiva::date >= b.lead_created_at
        LIMIT 1
      )
  )
),
    'atendimento', json_build_object(
      'semAtendimento', (SELECT COUNT(*)::int FROM leads_atendimento WHERE tem_lex = false AND is_online_atual = true),
      'emAtendimento',  (SELECT COUNT(*)::int FROM leads_atendimento WHERE tem_lex = true  AND is_online_atual = true),
      'atendido', (
        SELECT COUNT(*)::int FROM leads_periodo_a_chats_enriched e
        WHERE e.only_code = false AND e.lex_interagiu = true
      ),
      'semAtendimentoPeriodo', (
        SELECT COUNT(*)::int FROM leads_periodo_a_chats_enriched e
        WHERE e.only_code = false AND e.lex_interagiu = false
      ),
      'onlyCode', (
        SELECT COUNT(*)::int FROM leads_periodo_a_chats_enriched e
        WHERE e.only_code = true AND e.lead_falou = false
      ),
      'atendidoCadastrou', (
        SELECT COUNT(*)::int FROM leads_periodo_a_chats_enriched e
        WHERE e.only_code = false AND e.lex_interagiu = true AND e.cadastrou = true
      ),
      'onlyCodeCadastrou', (
        SELECT COUNT(*)::int FROM leads_periodo_a_chats_enriched e
        WHERE e.only_code = true AND e.lead_falou = false AND e.cadastrou = true
      )
    )
  ) AS content

)
SELECT secao, chave, valor::text AS valor
FROM (
  SELECT 'periodoA' AS secao, e.key AS chave, e.value AS valor
  FROM kpi, json_each(kpi.content->'periodoA') e
  WHERE kpi.content->'periodoA' IS NOT NULL
    AND json_typeof(kpi.content->'periodoA') = 'object'
  UNION ALL
  SELECT 'numerosDia', e.key, e.value
  FROM kpi, json_each(kpi.content->'numerosDia') e
  UNION ALL
  SELECT 'atendimento', e.key, e.value
  FROM kpi, json_each(kpi.content->'atendimento') e
) t
ORDER BY 1, 2;
