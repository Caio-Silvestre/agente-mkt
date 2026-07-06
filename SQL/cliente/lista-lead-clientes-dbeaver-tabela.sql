-- =============================================================================
-- Lista Lead Clientes v2 — TABELA (DBeaver)
-- Mesma lógica de lista-lead-clientes-dbeaver.sql, saída em linhas.
-- Filtro padrão: status_venda LIBERADO / LIBERADA
-- Ajuste cfg.start_a / end_a e status_venda_filter.
-- =============================================================================

WITH
cfg AS (
  SELECT
    DATE '2026-06-01' AS start_a,
    DATE '2026-06-30' AS end_a,
    ARRAY['LIBERADO', 'LIBERADA']::text[] AS status_venda_filter
),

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
    NULLIF(LOWER(TRIM(c.email)), '') AS email_norm,
    NULLIF(f_str_numero(c.telefone), '') AS telefone_norm,
    NULLIF(f_str_numero(c.cpfcnpj), '') AS cpf_norm,
    CASE WHEN c.cep IS NOT NULL AND c.numero IS NOT NULL
         THEN c.cep::text || '#' || c.numero::text ELSE NULL END AS cep_num_key,
    c.cep, c.numero
  FROM leads.clientes c CROSS JOIN cfg
  WHERE c.created_at >= cfg.start_a AND c.created_at < cfg.end_a + interval '1 day'
    AND c.origem IS DISTINCT FROM 'coonecta'
  UNION ALL
  SELECT
    'contato:' || ct.id::text,
    ct.created_at,
    NULL::text,
    'LP'::varchar(250) AS origem,
    NULL::text AS nome,
    ct.email,
    NULLIF(TRIM(ct.telefone), ''),
    NULL::text,
    NULL::text,
    NULL::text,
    NULLIF(LOWER(TRIM(ct.email)), ''),
    NULLIF(f_str_numero(ct.telefone), ''),
    NULL::text,
    NULL::text,
    NULL::text,
    NULL::text
  FROM leads.clientes_contatos ct CROSS JOIN cfg
  WHERE (
      NULLIF(LOWER(TRIM(ct.email)), '') IS NOT NULL
      OR NULLIF(f_str_numero(ct.telefone), '') IS NOT NULL
    )
    AND ct.created_at >= cfg.start_a AND ct.created_at < cfg.end_a + interval '1 day'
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
  ( SELECT DISTINCT ON (lb.lead_dedup_key) lb.* FROM leads_coorte_list lb
    WHERE lb.lead_dedup_key IS NOT NULL ORDER BY lb.lead_dedup_key, lb.created_at DESC, lb.lead_key DESC )
  UNION ALL
  ( SELECT lb.* FROM leads_coorte_list lb WHERE lb.lead_dedup_key IS NULL )
),
public_clientes_candidatos_list AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         pc.id AS public_cliente_id, pc.codigoproposta, pc.created_at AS pc_created_at, 1 AS match_rank
  FROM leads_canonical_list lc JOIN public.clientes pc ON lc.cpf_norm IS NOT NULL
   AND lc.cpf_norm = NULLIF(f_str_numero(pc.cpfcnpj), '')
  UNION ALL SELECT lc.lead_key, lc.created_at, pc.id, pc.codigoproposta, pc.created_at, 2
  FROM leads_canonical_list lc JOIN public.clientes pc ON lc.cep_num_key IS NOT NULL
   AND pc.cep IS NOT NULL AND pc.numero IS NOT NULL
   AND lc.cep_num_key = (pc.cep::text || '#' || pc.numero::text)
  UNION ALL SELECT lc.lead_key, lc.created_at, pc.id, pc.codigoproposta, pc.created_at, 3
  FROM leads_canonical_list lc JOIN public.clientes pc ON lc.email_norm IS NOT NULL
   AND NULLIF(LOWER(TRIM(pc.email)), '') IS NOT NULL
   AND lc.email_norm = NULLIF(LOWER(TRIM(pc.email)), '')
),
vendas_candidatos_list AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         v.codigoproposta, v.status, p.datavenda AS data_venda_efetiva, 1 AS match_rank
  FROM leads_canonical_list lc JOIN public.vendas v ON lc.cpf_norm IS NOT NULL AND v.cpfcnpj IS NOT NULL
   AND lc.cpf_norm = NULLIF(f_str_numero(v.cpfcnpj), '')
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  UNION ALL SELECT lc.lead_key, lc.created_at, v.codigoproposta, v.status, p.datavenda, pcc.match_rank
  FROM leads_canonical_list lc JOIN public_clientes_candidatos_list pcc ON pcc.lead_key = lc.lead_key
  JOIN public.vendas v ON v.codigoproposta = pcc.codigoproposta
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  UNION ALL SELECT lc.lead_key, lc.created_at, v.codigoproposta, v.status, p.datavenda, 2
  FROM leads_canonical_list lc JOIN public.vendas v ON v.codigoproposta IS NOT NULL
  JOIN public.clientes pc ON pc.codigoproposta = v.codigoproposta
  LEFT JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  WHERE lc.cep IS NOT NULL AND lc.numero IS NOT NULL AND pc.cep IS NOT NULL AND pc.numero IS NOT NULL
    AND lc.cep = pc.cep AND lc.numero::text = pc.numero::text
),
vendas_validas_list AS (
  SELECT vc.* FROM vendas_candidatos_list vc CROSS JOIN cfg
  WHERE vc.data_venda_efetiva IS NOT NULL
    AND vc.data_venda_efetiva::date >= vc.lead_created_at::date
    AND vc.data_venda_efetiva::date >= cfg.start_a
    AND vc.data_venda_efetiva::date <= cfg.end_a
),
venda_canonica_list AS (
  SELECT DISTINCT ON (lead_key) lead_key, codigoproposta, status, data_venda_efetiva, match_rank
  FROM vendas_validas_list
  ORDER BY lead_key,
    CASE WHEN status IN ('LIBERADA', 'LIBERADO') THEN 0 ELSE 1 END,
    match_rank ASC, data_venda_efetiva DESC NULLS LAST, codigoproposta DESC NULLS LAST
),
public_cliente_fallback_list AS (
  SELECT DISTINCT ON (pcc.lead_key)
    pcc.lead_key, pcc.public_cliente_id, pcc.pc_created_at, pcc.codigoproposta
  FROM public_clientes_candidatos_list pcc
  ORDER BY pcc.lead_key, pcc.match_rank ASC, pcc.pc_created_at DESC NULLS LAST, pcc.public_cliente_id DESC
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
    lb.created_at AS lead_created_at,
    vc.codigoproposta,
    vc.data_venda_efetiva,
    vc.status AS venda_status,
    vc.match_rank AS venda_match_rank
  FROM leads_canonical_list lb
  LEFT JOIN venda_canonica_list vc ON vc.lead_key = lb.lead_key
),
filtered AS (
  SELECT br.*
  FROM base_rows br
  CROSS JOIN cfg
  WHERE br.venda_status = ANY(cfg.status_venda_filter)
)

SELECT
  id,
  cohorte,
  nome,
  email,
  telefone,
  utm_source,
  utm_medium,
  utm_campaign,
  lead_created_at,
  data_venda_efetiva,
  codigoproposta,
  venda_status,
  venda_match_rank
FROM filtered
ORDER BY lead_created_at DESC, id DESC;

-- Total (compare com KPI vendas_liberadas self_sale + by_lex):
-- SELECT COUNT(*) AS total_liberadas FROM filtered;
