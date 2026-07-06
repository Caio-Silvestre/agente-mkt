/**
 * Node-RED — Function node: Funil + Pizzas UTM — Lead Cliente v2
 * SCRIPT AUTOCONTIDO — alinhado a kpi-lead-clientes.js e lista-lead-clientes.js
 *
 * JSON: periodoA/B → funis (baseGeral + clientes) + pizzas (utm_*)
 * Regras v2: dedup COALESCE(email, telefone), match CPF→CEP→email,
 * proposta created_at >= lead, venda via datavenda no período.
 */

// ─── SQL builders (match, dedup, período) ───────────────────────────────────

function buildPropostaPeriodWhere(from, to) {
  if (!from || !to) return "";
  return `
    AND p.created_at::date >= to_date('${from}', 'YYYY-MM-DD')
    AND p.created_at::date <= to_date('${to}', 'YYYY-MM-DD')`;
}

function buildVendaDatavendaPeriodWhere(from, to) {
  if (!from || !to) return "";
  return `
    AND p.datavenda::date >= to_date('${from}', 'YYYY-MM-DD')
    AND p.datavenda::date <= to_date('${to}', 'YYYY-MM-DD')`;
}

/** Filtro de período em propostas.created_at (propostas_validas) */
function buildPropostaPeriodFilter(alias, from, to) {
  if (!from || !to) return "";
  return `
    AND ${alias}.created_at::date >= to_date('${from}', 'YYYY-MM-DD')
    AND ${alias}.created_at::date <= to_date('${to}', 'YYYY-MM-DD')`;
}

/** Filtro de período em datavenda (vendas_validas) */
function buildVendaDatavendaPeriodFilter(alias, from, to) {
  if (!from || !to) return "";
  return `
    AND ${alias}::date >= to_date('${from}', 'YYYY-MM-DD')
    AND ${alias}::date <= to_date('${to}', 'YYYY-MM-DD')`;
}

function buildDateFilter(alias, from, to) {
  if (!from || !to) return "";
  return `
    AND ${alias}.created_at::date >= to_date('${from}', 'YYYY-MM-DD')
    AND ${alias}.created_at::date <= to_date('${to}', 'YYYY-MM-DD')`;
}

/**
 * @param {object} opts
 * @param {string} opts.suffix
 * @param {string} opts.leadCanonicalCte
 * @param {string} [opts.propostaPeriodWhere] - WHERE em propostas_periodo (sem AND inicial ok)
 * @param {string} [opts.vendaDatavendaWhere] - WHERE em vendas_periodo (em p.datavenda)
 * @param {string} [opts.propostaPeriodFilter] - AND em propostas_validas (legado)
 * @param {string} [opts.vendaPeriodFilter] - AND em vendas_validas (legado)
 * @param {string} [opts.vendaStatusWhere] - AND em vendas_periodo (ex.: status LIBERADO)
 */
function buildPropostasVendasCtes(opts) {
  const {
    suffix,
    leadCanonicalCte,
    propostaPeriodWhere = "",
    vendaDatavendaWhere = "",
    propostaPeriodFilter = "",
    vendaPeriodFilter = "",
    vendaStatusWhere = "",
  } = opts;
  const s = suffix;

  const ppWhere = propostaPeriodWhere || propostaPeriodFilter.replace(/\bp\./g, "pp.");
  const vpWhere = vendaDatavendaWhere
    || (vendaPeriodFilter
      ? vendaPeriodFilter.replace(/vc\.data_venda_efetiva/g, "p.datavenda")
      : "");

  return `
propostas_periodo${s} AS (
  SELECT
    p.id,
    p.created_at,
    p.codigoproposta,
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
  WHERE 1=1
  ${ppWhere}
),

propostas_match_raw${s} AS (
  SELECT l.lead_key, pp.id AS proposta_id, 1 AS match_rank
  FROM ${leadCanonicalCte} l
  INNER JOIN propostas_periodo${s} pp ON l.cpf_norm IS NOT NULL
    AND l.cpf_norm IN (pp.cpf_dc, pp.cpf_cc)
  UNION ALL
  SELECT l.lead_key, pp.id, 2
  FROM ${leadCanonicalCte} l
  INNER JOIN propostas_periodo${s} pp ON l.cep_num_key IS NOT NULL
    AND l.cep_num_key = pp.cep_num_key
  UNION ALL
  SELECT l.lead_key, pp.id, 3
  FROM ${leadCanonicalCte} l
  INNER JOIN propostas_periodo${s} pp ON l.email_norm IS NOT NULL
    AND l.email_norm = pp.email_norm
),

propostas_validas${s} AS (
  SELECT pmr.lead_key, pmr.proposta_id, pmr.match_rank
  FROM propostas_match_raw${s} pmr
  INNER JOIN ${leadCanonicalCte} lc ON lc.lead_key = pmr.lead_key
  INNER JOIN propostas_periodo${s} pp ON pp.id = pmr.proposta_id
  WHERE pp.created_at >= lc.created_at
  ${propostaPeriodFilter.replace(/\bp\./g, "pp.")}
),

propostas_pares${s} AS (
  SELECT DISTINCT ON (lead_key, proposta_id)
    lead_key, proposta_id, match_rank
  FROM propostas_validas${s}
  ORDER BY lead_key, proposta_id, match_rank ASC
),

propostas_por_lead${s} AS (
  SELECT pp.lead_key, COUNT(*)::int AS total_propostas
  FROM propostas_pares${s} pp
  GROUP BY pp.lead_key
),

public_clientes_candidatos${s} AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         pc.id AS public_cliente_id, pc.codigoproposta,
         pc.created_at AS pc_created_at, 1 AS match_rank
  FROM ${leadCanonicalCte} lc
  INNER JOIN public.clientes pc ON lc.cpf_norm IS NOT NULL
    AND lc.cpf_norm = NULLIF(f_str_numero(pc.cpfcnpj), '')
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.id, pc.codigoproposta, pc.created_at, 2
  FROM ${leadCanonicalCte} lc
  INNER JOIN public.clientes pc ON lc.cep_num_key IS NOT NULL
    AND lc.cep_num_key = (pc.cep::text || '#' || pc.numero::text)
  UNION ALL
  SELECT lc.lead_key, lc.created_at, pc.id, pc.codigoproposta, pc.created_at, 3
  FROM ${leadCanonicalCte} lc
  INNER JOIN public.clientes pc ON lc.email_norm IS NOT NULL
    AND lc.email_norm = NULLIF(LOWER(TRIM(pc.email)), '')
),

vendas_periodo${s} AS (
  SELECT
    v.codigoproposta,
    v.status,
    NULLIF(f_str_numero(v.cpfcnpj), '') AS cpf_norm,
    p.datavenda AS data_venda_efetiva
  FROM public.vendas v
  INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  WHERE p.datavenda IS NOT NULL
  ${vpWhere}
  ${vendaStatusWhere}
),

vendas_candidatos${s} AS (
  SELECT lc.lead_key, lc.created_at AS lead_created_at,
         vp.codigoproposta, vp.status, vp.data_venda_efetiva, 1 AS match_rank
  FROM ${leadCanonicalCte} lc
  INNER JOIN vendas_periodo${s} vp ON lc.cpf_norm IS NOT NULL
    AND lc.cpf_norm = vp.cpf_norm
  UNION ALL
  SELECT lc.lead_key, lc.created_at, vp.codigoproposta, vp.status, vp.data_venda_efetiva, pcc.match_rank
  FROM ${leadCanonicalCte} lc
  INNER JOIN public_clientes_candidatos${s} pcc ON pcc.lead_key = lc.lead_key
  INNER JOIN vendas_periodo${s} vp ON vp.codigoproposta = pcc.codigoproposta
  UNION ALL
  SELECT lc.lead_key, lc.created_at, vp.codigoproposta, vp.status, vp.data_venda_efetiva, 2
  FROM ${leadCanonicalCte} lc
  INNER JOIN public.clientes pc ON lc.cep IS NOT NULL AND lc.numero IS NOT NULL
    AND lc.cep = pc.cep AND lc.numero::text = pc.numero::text
  INNER JOIN vendas_periodo${s} vp ON vp.codigoproposta = pc.codigoproposta
),

vendas_validas${s} AS (
  SELECT vc.*
  FROM vendas_candidatos${s} vc
  WHERE vc.data_venda_efetiva::date >= vc.lead_created_at::date
  ${vendaPeriodFilter}
),

venda_canonica${s} AS (
  SELECT DISTINCT ON (lead_key)
    lead_key, codigoproposta, status, data_venda_efetiva, match_rank
  FROM vendas_validas${s}
  ORDER BY
    lead_key,
    CASE WHEN status IN ('LIBERADA', 'LIBERADO') THEN 0 ELSE 1 END,
    match_rank ASC,
    data_venda_efetiva DESC NULLS LAST,
    codigoproposta DESC NULLS LAST
),

vendas_flags${s} AS (
  SELECT
    vv.lead_key,
    BOOL_OR(vv.status IS NOT NULL AND vv.status NOT ILIKE '%CANCEL%') AS tem_venda,
    BOOL_OR(vv.status IN ('LIBERADA', 'LIBERADO')) AS tem_liberada,
    BOOL_OR(vv.status IS NOT NULL AND vv.status ILIKE '%CANCEL%') AS tem_cancelada
  FROM vendas_validas${s} vv
  GROUP BY vv.lead_key
)`;
}

/** Chamar UMA vez por query (KPI usa vários sufixos). */
function buildContatosLookupCtes() {
  return `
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
)`;
}

const MENSAGENS_SISTEMA_SQL = MENSAGENS_SISTEMA_CHAT.map((m) => `'${m}'`).join(", ");

const ORIGEM_LP = "LP";
const ORIGENS_EXCLUIDAS = ["coonecta"];

function buildOrigemExcluidaFilter(alias = "c") {
  const col = alias ? `${alias}.origem` : "origem";
  return ORIGENS_EXCLUIDAS.map((o) => `AND ${col} IS DISTINCT FROM '${o}'`).join("\n    ");
}

function buildCohorteExpr(alias = "lb") {
  return `CASE WHEN ${alias}.ws_channel_id IS NOT NULL OR COALESCE(${alias}.origem, '${ORIGEM_LP}') <> '${ORIGEM_LP}' THEN 'lex' ELSE 'self_sale' END`;
}

function buildLeadBaseCtes(opts) {
  const {
    suffix,
    leadPeriodFilterClientes = "",
    leadPeriodFilterContatos = "",
    diaFilterClientes = "",
    diaFilterContatos = "",
  } = opts;

  const cFilter = diaFilterClientes || leadPeriodFilterClientes;
  const ctFilter = diaFilterContatos || leadPeriodFilterContatos;

  return `
leads_base${suffix} AS (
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
    CASE WHEN c.cep IS NOT NULL AND c.numero IS NOT NULL
         THEN c.cep::text || '#' || c.numero::text END AS cep_num_key,
    c.cep,
    c.numero
  FROM leads.clientes c
  WHERE 1=1
    AND c.origem IS DISTINCT FROM 'coonecta'
  ${cFilter}

  UNION ALL

  SELECT
    'contato:' || ct.id::text AS lead_key,
    ct.created_at,
    NULL::text AS ws_channel_id,
    'LP'::varchar(250) AS origem,
    NULL::text AS nome,
    ct.email,
    NULLIF(TRIM(ct.telefone), '') AS telefone,
    NULL::text AS utm_source,
    NULL::text AS utm_medium,
    NULL::text AS utm_campaign,
    NULL::text AS utm_content,
    NULL::text AS utm_term,
    NULLIF(LOWER(TRIM(ct.email)), '') AS email_norm,
    NULLIF(f_str_numero(ct.telefone), '') AS telefone_norm,
    NULL::text AS cpf_norm,
    NULL::text AS uc_norm,
    NULL::text AS cep_num_key,
    NULL::text AS cep,
    NULL::text AS numero
  FROM leads.clientes_contatos ct
  WHERE (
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
  ${ctFilter}
),
leads_coorte${suffix} AS (
  SELECT
    lb.*,
    ${buildCohorteExpr("lb")} AS cohorte,
    COALESCE(lb.email_norm, lb.telefone_norm) AS lead_dedup_key
  FROM leads_base${suffix} lb
),
leads_total_por_coorte${suffix} AS (
  SELECT cohorte, COUNT(*)::int AS total_leads
  FROM leads_coorte${suffix}
  GROUP BY cohorte
),
leads_canonical${suffix} AS (
  (
    SELECT DISTINCT ON (lb.lead_dedup_key) lb.*
    FROM leads_coorte${suffix} lb
    WHERE lb.lead_dedup_key IS NOT NULL
    ORDER BY lb.lead_dedup_key, lb.created_at DESC, lb.lead_key DESC
  )
  UNION ALL
  (
    SELECT lb.*
    FROM leads_coorte${suffix} lb
    WHERE lb.lead_dedup_key IS NULL
  )
),
leads_email_dedup${suffix} AS (
  SELECT *
  FROM leads_canonical${suffix}
  WHERE lead_dedup_key IS NOT NULL
)`;
}


// ─── Lógica do endpoint ──────────────────────────────────────────────────────

const data = msg.payload || {};

const startDate = data.startDate ?? data.data_inicio ?? null;
const endDate = data.endDate ?? data.data_fim ?? null;
const compareEnabled = data.compareEnabled !== false;
const startDate2 = compareEnabled ? (data.startDate2 ?? null) : null;
const endDate2 = compareEnabled ? (data.endDate2 ?? null) : null;

if (!startDate || !endDate) {
  msg.statusCode = 400;
  msg.payload = { error: "startDate e endDate são obrigatórios (YYYY-MM-DD)" };
  return msg;
}

const hasPeriodoA = true;
const hasPeriodoB = Boolean(startDate2 && endDate2);

const filtroPeriodoA_c = buildDateFilter("c", startDate, endDate);
const filtroPeriodoB_c = buildDateFilter("c", startDate2, endDate2);
const filtroPeriodoA_ct = buildDateFilter("ct", startDate, endDate);
const filtroPeriodoB_ct = buildDateFilter("ct", startDate2, endDate2);

const propostaWhereA = buildPropostaPeriodWhere(startDate, endDate);
const propostaWhereB = hasPeriodoB ? buildPropostaPeriodWhere(startDate2, endDate2) : "";
const vendaWhereA = buildVendaDatavendaPeriodWhere(startDate, endDate);
const vendaWhereB = hasPeriodoB ? buildVendaDatavendaPeriodWhere(startDate2, endDate2) : "";


const buildFunilPeriodBlock = (suffix, hasPeriodo, filtroC, filtroCt, propostaWhere, vendaWhere) => {
  if (!hasPeriodo) return "";
  const s = suffix;
  return `,
${buildLeadBaseCtes({
  suffix: s,
  leadPeriodFilterClientes: filtroC,
  leadPeriodFilterContatos: filtroCt,
})},
${buildPropostasVendasCtes({
  suffix: s,
  leadCanonicalCte: `leads_canonical${s}`,
  propostaPeriodWhere: propostaWhere,
  vendaDatavendaWhere: vendaWhere,
})},
utm_source_counts${s} AS (
  SELECT COALESCE(NULLIF(TRIM(utm_source), ''), 'sem_utm_source') AS label, COUNT(*)::int AS value
  FROM leads_canonical${s}
  GROUP BY COALESCE(NULLIF(TRIM(utm_source), ''), 'sem_utm_source')
),
utm_medium_counts${s} AS (
  SELECT COALESCE(NULLIF(TRIM(utm_medium), ''), 'sem_utm_medium') AS label, COUNT(*)::int AS value
  FROM leads_canonical${s}
  GROUP BY COALESCE(NULLIF(TRIM(utm_medium), ''), 'sem_utm_medium')
),
utm_campaign_counts${s} AS (
  SELECT COALESCE(NULLIF(TRIM(utm_campaign), ''), 'sem_utm_campaign') AS label, COUNT(*)::int AS value
  FROM leads_canonical${s}
  GROUP BY COALESCE(NULLIF(TRIM(utm_campaign), ''), 'sem_utm_campaign')
),
utm_content_counts${s} AS (
  SELECT COALESCE(NULLIF(TRIM(utm_content), ''), 'sem_utm_content') AS label, COUNT(*)::int AS value
  FROM leads_canonical${s}
  GROUP BY COALESCE(NULLIF(TRIM(utm_content), ''), 'sem_utm_content')
),
utm_term_counts${s} AS (
  SELECT COALESCE(NULLIF(TRIM(utm_term), ''), 'sem_utm_term') AS label, COUNT(*)::int AS value
  FROM leads_canonical${s}
  GROUP BY COALESCE(NULLIF(TRIM(utm_term), ''), 'sem_utm_term')
),
propostas_gerais${s} AS (
  SELECT COUNT(*)::int AS total FROM propostas_periodo${s}
),
vendas_gerais${s} AS (
  SELECT COUNT(DISTINCT codigoproposta)::int AS total FROM vendas_periodo${s}
),
vendas_liberadas_gerais${s} AS (
  SELECT COUNT(DISTINCT codigoproposta)::int AS total
  FROM vendas_periodo${s}
  WHERE status IN ('LIBERADA', 'LIBERADO')
)`;
};


const buildPeriodoJson = (s) => `
json_build_object(
  'funis',
    json_build_object(
      'baseGeral',
        json_build_array(
          json_build_object('etapa','Propostas Geradas','quantidade',(SELECT total FROM propostas_gerais_${s}),'descricao_original','PROPOSTAS_GERAIS'),
          json_build_object('etapa','Vendas','quantidade',(SELECT total FROM vendas_gerais_${s}),'descricao_original','VENDAS_GERAIS'),
          json_build_object('etapa','Vendas Liberadas','quantidade',(SELECT total FROM vendas_liberadas_gerais_${s}),'descricao_original','VENDAS_LIBERADAS_GERAIS')
        ),
      'clientes',
        json_build_array(
          json_build_object('etapa','Leads Únicos','quantidade',(SELECT COUNT(*)::int FROM leads_canonical_${s} WHERE lead_dedup_key IS NOT NULL),'descricao_original','LEADS_UNICOS'),
          json_build_object('etapa','Propostas Geradas','quantidade',(SELECT COUNT(*)::int FROM leads_canonical_${s} l JOIN propostas_por_lead_${s} p ON p.lead_key = l.lead_key WHERE p.total_propostas > 0),'descricao_original','PROPOSTAS_GERADAS'),
          json_build_object('etapa','Vendas','quantidade',(SELECT COUNT(*)::int FROM leads_canonical_${s} l JOIN vendas_flags_${s} v ON v.lead_key = l.lead_key WHERE v.tem_venda IS TRUE),'descricao_original','VENDAS'),
          json_build_object('etapa','Vendas Liberadas','quantidade',(SELECT COUNT(*)::int FROM leads_canonical_${s} l JOIN vendas_flags_${s} v ON v.lead_key = l.lead_key WHERE v.tem_liberada IS TRUE),'descricao_original','VENDAS_LIBERADAS')
        )
    ),
  'pizzas',
    json_build_array(
      json_build_object('id','utmSource','title','Relatório em Pizza por utm_source','slices',(SELECT COALESCE(json_agg(json_build_object('key', label, 'label', label, 'value', value) ORDER BY value DESC, label),'[]'::json) FROM utm_source_counts_${s})),
      json_build_object('id','utmMedium','title','Relatório em Pizza por utm_medium','slices',(SELECT COALESCE(json_agg(json_build_object('key', label, 'label', label, 'value', value) ORDER BY value DESC, label),'[]'::json) FROM utm_medium_counts_${s})),
      json_build_object('id','utmCampaign','title','Relatório em Pizza por utm_campaign','slices',(SELECT COALESCE(json_agg(json_build_object('key', label, 'label', label, 'value', value) ORDER BY value DESC, label),'[]'::json) FROM utm_campaign_counts_${s})),
      json_build_object('id','utmContent','title','Relatório em Pizza por utm_content','slices',(SELECT COALESCE(json_agg(json_build_object('key', label, 'label', label, 'value', value) ORDER BY value DESC, label),'[]'::json) FROM utm_content_counts_${s})),
      json_build_object('id','utmTerm','title','Relatório em Pizza por utm_term','slices',(SELECT COALESCE(json_agg(json_build_object('key', label, 'label', label, 'value', value) ORDER BY value DESC, label),'[]'::json) FROM utm_term_counts_${s}))
    )
)`;

msg.query = `
WITH
${buildContatosLookupCtes()}
${buildFunilPeriodBlock("_a", hasPeriodoA, filtroPeriodoA_c, filtroPeriodoA_ct, propostaWhereA, vendaWhereA)}
${buildFunilPeriodBlock("_b", hasPeriodoB, filtroPeriodoB_c, filtroPeriodoB_ct, propostaWhereB, vendaWhereB)}

SELECT
  json_build_object(
    'periodoA', ${hasPeriodoA ? buildPeriodoJson("a") : "NULL"},
    'periodoB', ${hasPeriodoB ? buildPeriodoJson("b") : "NULL"}
  ) AS content
;
`.trim();

return msg;
