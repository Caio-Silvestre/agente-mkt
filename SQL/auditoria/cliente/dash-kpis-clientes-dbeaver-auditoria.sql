-- =============================================================================
-- Dashboard KPIs — Lead Cliente v2 — AUDITORIA vendas LIBERADAS (DBeaver) — otimizado
-- Lista cada lead canônico com venda LIBERADA/LIBERADO no período.
-- Ajuste start_a / end_a em cfg.
--
-- Performance: restringe vendas_periodo (datavenda + status) antes do match.
-- =============================================================================

WITH
cfg AS (
  SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a
),

clientes_emails AS (
  SELECT DISTINCT NULLIF(LOWER(TRIM(email)), '') AS v
  FROM leads.clientes
  WHERE NULLIF(LOWER(TRIM(email)), '') IS NOT NULL
    AND origem IS DISTINCT FROM 'coonecta'
),
clientes_telefones AS (
  SELECT DISTINCT NULLIF(f_str_numero(telefone), '') AS v
  FROM leads.clientes
  WHERE NULLIF(f_str_numero(telefone), '') IS NOT NULL
    AND origem IS DISTINCT FROM 'coonecta'
),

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
         THEN c.cep::text || '#' || c.numero::text END AS cep_num_key,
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
    NULLIF(LOWER(TRIM(ct.email)), ''),
    NULLIF(f_str_numero(ct.telefone), ''),
    NULL::text,
    NULL::text,
    NULL::text,
    NULL::text
  FROM leads.clientes_contatos ct
  CROSS JOIN cfg
  WHERE ct.created_at >= cfg.start_a
    AND ct.created_at < cfg.end_a + interval '1 day'
    AND (
      NULLIF(LOWER(TRIM(ct.email)), '') IS NOT NULL
      OR NULLIF(f_str_numero(ct.telefone), '') IS NOT NULL
    )
    AND NOT EXISTS (
      SELECT 1 FROM clientes_emails e
      WHERE e.v = NULLIF(LOWER(TRIM(ct.email)), '')
    )
    AND NOT EXISTS (
      SELECT 1 FROM clientes_telefones t
      WHERE t.v = NULLIF(f_str_numero(ct.telefone), '')
    )
),

leads_coorte_a AS (
  SELECT
    lb.*,
    CASE WHEN lb.ws_channel_id IS NOT NULL OR COALESCE(lb.origem, 'LP') <> 'LP' THEN 'lex' ELSE 'self_sale' END AS cohorte,
    COALESCE(lb.email_norm, lb.telefone_norm) AS lead_dedup_key
  FROM leads_base_a lb
),

leads_canonical_a AS (
  (
    SELECT DISTINCT ON (lb.lead_dedup_key) lb.*
    FROM leads_coorte_a lb
    WHERE lb.lead_dedup_key IS NOT NULL
    ORDER BY lb.lead_dedup_key, lb.created_at DESC, lb.lead_key DESC
  )
  UNION ALL
  (
    SELECT lb.*
    FROM leads_coorte_a lb
    WHERE lb.lead_dedup_key IS NULL
  )
),

/* Só vendas LIBERADAS com datavenda no período */
vendas_periodo_liberadas AS (
  SELECT
    v.codigoproposta,
    v.status,
    NULLIF(f_str_numero(v.cpfcnpj), '') AS cpf_norm,
    p.datavenda AS data_venda_efetiva
  FROM public.vendas v
  INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  CROSS JOIN cfg
  WHERE p.datavenda IS NOT NULL
    AND p.datavenda::date BETWEEN cfg.start_a AND cfg.end_a
    AND v.status IN ('LIBERADA', 'LIBERADO')
),

public_clientes_candidatos_a AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at, pc.codigoproposta, 1 AS match_rank
  FROM leads_canonical_a lc
  INNER JOIN public.clientes pc ON lc.cpf_norm IS NOT NULL
    AND lc.cpf_norm = NULLIF(f_str_numero(pc.cpfcnpj), '')
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.codigoproposta, 2
  FROM leads_canonical_a lc
  INNER JOIN public.clientes pc ON lc.cep_num_key IS NOT NULL
    AND lc.cep_num_key = (pc.cep::text || '#' || pc.numero::text)
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.codigoproposta, 3
  FROM leads_canonical_a lc
  INNER JOIN public.clientes pc ON lc.email_norm IS NOT NULL
    AND lc.email_norm = NULLIF(LOWER(TRIM(pc.email)), '')
),

vendas_match_a AS (
  SELECT lc.lead_key, lc.cohorte, lc.email_norm, lc.cpf_norm, lc.cep_num_key,
         lc.created_at AS lead_created_at,
         vp.codigoproposta, vp.status, vp.data_venda_efetiva, 1 AS match_rank
  FROM leads_canonical_a lc
  INNER JOIN vendas_periodo_liberadas vp ON lc.cpf_norm IS NOT NULL
    AND lc.cpf_norm = vp.cpf_norm
    AND vp.data_venda_efetiva::date >= lc.created_at::date

  UNION ALL

  SELECT lc.lead_key, lc.cohorte, lc.email_norm, lc.cpf_norm, lc.cep_num_key,
         lc.created_at, vp.codigoproposta, vp.status, vp.data_venda_efetiva, pcc.match_rank
  FROM leads_canonical_a lc
  INNER JOIN public_clientes_candidatos_a pcc ON pcc.lead_key = lc.lead_key
  INNER JOIN vendas_periodo_liberadas vp ON vp.codigoproposta = pcc.codigoproposta
    AND vp.data_venda_efetiva::date >= lc.created_at::date

  UNION ALL

  SELECT lc.lead_key, lc.cohorte, lc.email_norm, lc.cpf_norm, lc.cep_num_key,
         lc.created_at, vp.codigoproposta, vp.status, vp.data_venda_efetiva, 2
  FROM leads_canonical_a lc
  INNER JOIN public.clientes pc ON lc.cep IS NOT NULL AND lc.numero IS NOT NULL
    AND lc.cep = pc.cep AND lc.numero::text = pc.numero::text
  INNER JOIN vendas_periodo_liberadas vp ON vp.codigoproposta = pc.codigoproposta
    AND vp.data_venda_efetiva::date >= lc.created_at::date
),

venda_canonica_a AS (
  SELECT DISTINCT ON (lead_key)
    lead_key,
    cohorte,
    email_norm,
    cpf_norm,
    cep_num_key,
    lead_created_at,
    codigoproposta,
    status,
    data_venda_efetiva,
    match_rank
  FROM vendas_match_a
  ORDER BY lead_key, match_rank ASC, data_venda_efetiva DESC NULLS LAST, codigoproposta DESC
)

SELECT
  lead_key,
  cohorte,
  email_norm,
  cpf_norm,
  cep_num_key,
  lead_created_at,
  codigoproposta,
  status AS venda_status,
  data_venda_efetiva,
  match_rank AS venda_match_rank
FROM venda_canonica_a
ORDER BY data_venda_efetiva, cohorte, lead_key;
