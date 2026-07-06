-- =============================================================================
-- Dashboard KPIs — Lead Cliente v2 — RESUMO TABELA (DBeaver) — otimizado
-- Mesma lógica de dash-kpis-clientes-dbeaver.sql, saída em linhas.
-- Ajuste start_a / end_a em cfg.
--
-- Performance: propostas/vendas filtradas ANTES do match; KPI em 1 GROUP BY;
-- contatos exclusivos via sets (evita NOT EXISTS com OR em leads.clientes).
--
-- Índices úteis (se ainda lento):
--   leads.clientes (created_at)
--   leads.clientes_contatos (created_at)
--   public.propostas (created_at), (datavenda)
--   public.vendas (codigoproposta)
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

leads_total_por_coorte_a AS (
  SELECT cohorte, COUNT(*)::int AS total_leads
  FROM leads_coorte_a
  GROUP BY cohorte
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

/* ── Propostas: só do período, depois match ── */
propostas_periodo AS (
  SELECT
    p.id,
    p.created_at,
    NULLIF(f_str_numero(p.dados_cliente->>'cpfCnpj'), '') AS cpf_dc,
    NULLIF(f_str_numero(p.cliente_complemento->>'cpfCnpj'), '') AS cpf_cc,
    CASE WHEN p.cep IS NOT NULL AND p.numero IS NOT NULL
         THEN p.cep::text || '#' || p.numero::text END AS cep_num_key,
    NULLIF(LOWER(TRIM(COALESCE(
      p.dados_cliente->>'email',
      p.dados_cliente->>'Email',
      p.cliente_complemento->>'email'
    ))), '') AS email_norm
  FROM public.propostas p
  CROSS JOIN cfg
  WHERE p.created_at::date BETWEEN cfg.start_a AND cfg.end_a
),

propostas_match_raw_a AS (
  SELECT l.lead_key, pp.id AS proposta_id, 1 AS match_rank
  FROM leads_canonical_a l
  INNER JOIN propostas_periodo pp ON l.cpf_norm IS NOT NULL
    AND l.cpf_norm IN (pp.cpf_dc, pp.cpf_cc)
  UNION ALL
  SELECT l.lead_key, pp.id, 2
  FROM leads_canonical_a l
  INNER JOIN propostas_periodo pp ON l.cep_num_key IS NOT NULL
    AND l.cep_num_key = pp.cep_num_key
  UNION ALL
  SELECT l.lead_key, pp.id, 3
  FROM leads_canonical_a l
  INNER JOIN propostas_periodo pp ON l.email_norm IS NOT NULL
    AND l.email_norm = pp.email_norm
),

propostas_validas_a AS (
  SELECT DISTINCT pmr.lead_key, pmr.proposta_id
  FROM propostas_match_raw_a pmr
  INNER JOIN leads_canonical_a lc ON lc.lead_key = pmr.lead_key
  INNER JOIN propostas_periodo pp ON pp.id = pmr.proposta_id
  WHERE pp.created_at >= lc.created_at
),

propostas_por_lead_a AS (
  SELECT lead_key, COUNT(*)::int AS total_propostas
  FROM propostas_validas_a
  GROUP BY lead_key
),

/* ── Vendas: só com datavenda no período ── */
vendas_periodo AS (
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

vendas_candidatos_a AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         vp.codigoproposta, vp.status, vp.data_venda_efetiva, 1 AS match_rank
  FROM leads_canonical_a lc
  INNER JOIN vendas_periodo vp ON lc.cpf_norm IS NOT NULL
    AND lc.cpf_norm = vp.cpf_norm
  UNION ALL
  SELECT lc.lead_key, lc.created_at, vp.codigoproposta, vp.status, vp.data_venda_efetiva, pcc.match_rank
  FROM leads_canonical_a lc
  INNER JOIN public_clientes_candidatos_a pcc ON pcc.lead_key = lc.lead_key
  INNER JOIN vendas_periodo vp ON vp.codigoproposta = pcc.codigoproposta
  UNION ALL
  SELECT lc.lead_key, lc.created_at, vp.codigoproposta, vp.status, vp.data_venda_efetiva, 2
  FROM leads_canonical_a lc
  INNER JOIN public.clientes pc ON lc.cep IS NOT NULL AND lc.numero IS NOT NULL
    AND lc.cep = pc.cep AND lc.numero::text = pc.numero::text
  INNER JOIN vendas_periodo vp ON vp.codigoproposta = pc.codigoproposta
),

vendas_validas_a AS (
  SELECT vc.*
  FROM vendas_candidatos_a vc
  WHERE vc.data_venda_efetiva::date >= vc.lead_created_at::date
),

vendas_flags_a AS (
  SELECT
    lead_key,
    BOOL_OR(status IS NOT NULL AND status NOT ILIKE '%CANCEL%') AS tem_venda,
    BOOL_OR(status IN ('LIBERADA', 'LIBERADO')) AS tem_liberada,
    BOOL_OR(status IS NOT NULL AND status ILIKE '%CANCEL%') AS tem_cancelada
  FROM vendas_validas_a
  GROUP BY lead_key
),

/* ── Uma passagem por coorte (em vez de 12 subqueries) ── */
metricas_coorte AS (
  SELECT
    l.cohorte AS coorte,
    COUNT(*) FILTER (WHERE l.lead_dedup_key IS NOT NULL)::int AS leads_unicos,
    COUNT(*) FILTER (WHERE p.total_propostas > 0)::int AS propostas_geradas,
    COUNT(*) FILTER (WHERE v.tem_venda)::int AS vendas_realizadas,
    COUNT(*) FILTER (WHERE v.tem_liberada)::int AS vendas_liberadas,
    COUNT(*) FILTER (WHERE v.tem_cancelada)::int AS vendas_canceladas
  FROM leads_canonical_a l
  LEFT JOIN propostas_por_lead_a p ON p.lead_key = l.lead_key
  LEFT JOIN vendas_flags_a v ON v.lead_key = l.lead_key
  GROUP BY l.cohorte
),

kpi AS (
  SELECT
    CASE t.cohorte WHEN 'lex' THEN 'by_lex' ELSE t.cohorte END AS coorte,
    t.total_leads,
    COALESCE(m.leads_unicos, 0) AS leads_unicos,
    COALESCE(m.propostas_geradas, 0) AS propostas_geradas,
    COALESCE(m.vendas_realizadas, 0) AS vendas_realizadas,
    COALESCE(m.vendas_liberadas, 0) AS vendas_liberadas,
    COALESCE(m.vendas_canceladas, 0) AS vendas_canceladas
  FROM leads_total_por_coorte_a t
  LEFT JOIN metricas_coorte m ON m.coorte = t.cohorte
)

SELECT * FROM kpi
UNION ALL
SELECT
  'TOTAL'::text,
  SUM(total_leads),
  SUM(leads_unicos),
  SUM(propostas_geradas),
  SUM(vendas_realizadas),
  SUM(vendas_liberadas),
  SUM(vendas_canceladas)
FROM kpi
ORDER BY coorte;
