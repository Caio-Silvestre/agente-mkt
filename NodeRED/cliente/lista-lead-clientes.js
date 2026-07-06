/**
 * Node-RED — Function node: Lista Lead Clientes (newClientes)
 * SCRIPT AUTOCONTIDO — cole este arquivo inteiro no function node.
 * Não usa require/module. Gerado por scripts/inline-lib.js
 */

// ─── SQL builders (match, dedup, período) ───────────────────────────────────
const MENSAGENS_SISTEMA_CHAT = [
  "Lead entrou no chat",
  "Lead saiu do chat",
  "Consultor entrou no chat",
  "Consultor saiu no chat",
];

const MENSAGENS_SISTEMA_SQL = MENSAGENS_SISTEMA_CHAT.map((m) => `'${m}'`).join(", ");

const ORIGEM_LP = "LP";

/** Origens ignoradas nos KPIs (não entram em nenhuma coorte). */
const ORIGENS_EXCLUIDAS = ["coonecta"];

function buildOrigemExcluidaFilter(alias = "c") {
  const col = alias ? `${alias}.origem` : "origem";
  return ORIGENS_EXCLUIDAS.map(
    (o) => `AND ${col} IS DISTINCT FROM '${o}'`
  ).join("\n    ");
}

/** lex: chat OU origem fora da LP oficial (ex. lp-lovable). self_sale: sem chat e origem LP. */
function buildCohorteExpr(alias = "lb") {
  return `CASE WHEN ${alias}.ws_channel_id IS NOT NULL OR COALESCE(${alias}.origem, '${ORIGEM_LP}') <> '${ORIGEM_LP}' THEN 'lex' ELSE 'self_sale' END`;
}

function buildChatRealtimeCtes() {
  return `
canais_cliente AS (
  SELECT DISTINCT c.ws_channel_id AS channel_id
  FROM leads.clientes c
  WHERE c.ws_channel_id IS NOT NULL
    ${buildOrigemExcluidaFilter("c")}
),
canais_realtime AS (
  SELECT
    cm.channel_id,
    BOOL_OR(cm.token_cliente IS NOT NULL) AS tem_cliente,
    BOOL_OR(
      cm.id_lex IS NOT NULL
      AND (
        (cm.content IS NOT NULL AND cm.content NOT IN (${MENSAGENS_SISTEMA_SQL}))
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
  SELECT *
  FROM canais_realtime
  WHERE tem_cliente = true
)`;
}

function buildLexInteragiuExists(channelRef) {
  return `EXISTS (
    SELECT 1
    FROM leads.chat_messages cm
    WHERE cm.channel_id = ${channelRef}
      AND cm.id_lex IS NOT NULL
      AND (
        (cm.content IS NOT NULL AND cm.content NOT IN (${MENSAGENS_SISTEMA_SQL}))
        OR cm.attachment_url IS NOT NULL
      )
    LIMIT 1
  )`;
}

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

function buildVendaStatusWhere(statusList) {
  if (!statusList || !statusList.length) return "";
  const expanded = expandStatusVendaValues(statusList);
  const vals = expanded.map((s) => `'${String(s).replace(/'/g, "''")}'`).join(", ");
  return `AND v.status IN (${vals})`;
}

/** LIBERADO e LIBERADA são equivalentes no filtro da UI */
function expandStatusVendaValues(arr) {
  const out = new Set((arr || []).map(String).filter(Boolean));
  if (out.has("LIBERADO") || out.has("LIBERADA")) {
    out.add("LIBERADO");
    out.add("LIBERADA");
  }
  return [...out];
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

/** Agregação KPI em uma passagem (evita dezenas de subqueries) */
function buildKpiMetricasCte(suffix) {
  const s = suffix;
  return `
metricas_coorte${s} AS (
  SELECT
    l.cohorte,
    COUNT(*) FILTER (WHERE l.lead_dedup_key IS NOT NULL)::int AS leads_unicos,
    COUNT(*) FILTER (WHERE p.total_propostas > 0)::int AS propostas_geradas,
    COUNT(*) FILTER (WHERE v.tem_venda)::int AS vendas_realizadas,
    COUNT(*) FILTER (WHERE v.tem_liberada)::int AS vendas_liberadas,
    COUNT(*) FILTER (WHERE v.tem_cancelada)::int AS vendas_canceladas
  FROM leads_canonical${s} l
  LEFT JOIN propostas_por_lead${s} p ON p.lead_key = l.lead_key
  LEFT JOIN vendas_flags${s} v ON v.lead_key = l.lead_key
  GROUP BY l.cohorte
)`;
}

function buildKpiCoorteJson(suffix, cohorteDb, label) {
  const s = suffix;
  const cohorteSql = `'${cohorteDb}'`;
  return `
json_build_object(
  'total_leads', COALESCE((SELECT total_leads FROM leads_total_por_coorte${s} WHERE cohorte=${cohorteSql}), 0),
  'leads_unicos', COALESCE((SELECT leads_unicos FROM metricas_coorte${s} WHERE cohorte=${cohorteSql}), 0),
  'propostas_geradas', COALESCE((SELECT propostas_geradas FROM metricas_coorte${s} WHERE cohorte=${cohorteSql}), 0),
  'vendas_realizadas', COALESCE((SELECT vendas_realizadas FROM metricas_coorte${s} WHERE cohorte=${cohorteSql}), 0),
  'vendas_liberadas', COALESCE((SELECT vendas_liberadas FROM metricas_coorte${s} WHERE cohorte=${cohorteSql}), 0),
  'vendas_canceladas', COALESCE((SELECT vendas_canceladas FROM metricas_coorte${s} WHERE cohorte=${cohorteSql}), 0)
)`;
}

/** Chamar UMA vez por query (KPI usa vários sufixos). */
function buildContatosLookupCtes() {
  return `
clientes_emails AS (
  SELECT DISTINCT NULLIF(LOWER(TRIM(email)), '') AS v
  FROM leads.clientes
  WHERE NULLIF(LOWER(TRIM(email)), '') IS NOT NULL
    ${buildOrigemExcluidaFilter()}
),
clientes_telefones AS (
  SELECT DISTINCT NULLIF(f_str_numero(telefone), '') AS v
  FROM leads.clientes
  WHERE NULLIF(f_str_numero(telefone), '') IS NOT NULL
    ${buildOrigemExcluidaFilter()}
)`;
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
    ${buildOrigemExcluidaFilter("c")}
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
const filters = data.filters || data || {};

const startDate = filters.startDate ?? filters.data_inicio ?? null;
const endDate = filters.endDate ?? filters.data_fim ?? null;

if (!startDate || !endDate) {
  msg.statusCode = 400;
  msg.payload = { error: "startDate e endDate são obrigatórios (YYYY-MM-DD)" };
  return msg;
}

const page = parseInt(filters.page ?? 1, 10) || 1;
const per_page = parseInt(filters.per_page ?? filters.perPage ?? 10, 10) || 10;
const offset = (page - 1) * per_page;

msg.data = { page, per_page };

const search = String(filters.search ?? "").trim();

const utm_source = Array.isArray(filters.utm_source)
  ? filters.utm_source.map(String).filter(Boolean)
  : [];
const utm_medium = Array.isArray(filters.utm_medium)
  ? filters.utm_medium.map(String).filter(Boolean)
  : [];
const utm_campaign = Array.isArray(filters.utm_campaign)
  ? filters.utm_campaign.map(String).filter(Boolean)
  : [];
const utm_content = Array.isArray(filters.utm_content)
  ? filters.utm_content.map(String).filter(Boolean)
  : [];
const utm_term = Array.isArray(filters.utm_term)
  ? filters.utm_term.map(String).filter(Boolean)
  : [];

const status_cliente = Array.isArray(filters.status_cliente)
  ? filters.status_cliente.map(String).filter(Boolean)
  : [];
const status_venda = expandStatusVendaValues(
  Array.isArray(filters.status_venda)
    ? filters.status_venda.map(String).filter(Boolean)
    : []
);

const filtroPeriodoClientes = buildDateFilter("c", startDate, endDate);
const filtroPeriodoContatos = buildDateFilter("ct", startDate, endDate);
const propostaPeriodWhere = buildPropostaPeriodWhere(startDate, endDate);
const vendaDatavendaWhere = buildVendaDatavendaPeriodWhere(startDate, endDate);
const vendaStatusWhere = buildVendaStatusWhere(status_venda);

const sqlString = (v) => `'${String(v).replace(/'/g, "''")}'`;
const listSql = (arr) => (arr.length ? `(${arr.map(sqlString).join(",")})` : "");

const filtroBusca = search
  ? `
    AND (
      COALESCE(lb.nome, '') ILIKE '%' || ${sqlString(search)} || '%'
      OR COALESCE(lb.email, '') ILIKE '%' || ${sqlString(search)} || '%'
      OR COALESCE(lb.telefone, '') ILIKE '%' || ${sqlString(search)} || '%'
      OR COALESCE(lb.utm_source,'') ILIKE '%' || ${sqlString(search)} || '%'
      OR COALESCE(lb.utm_medium,'') ILIKE '%' || ${sqlString(search)} || '%'
      OR COALESCE(lb.utm_campaign,'') ILIKE '%' || ${sqlString(search)} || '%'
      OR COALESCE(lb.utm_content,'') ILIKE '%' || ${sqlString(search)} || '%'
      OR COALESCE(lb.utm_term,'') ILIKE '%' || ${sqlString(search)} || '%'
    )
  `
  : "";

const filtroUtmDimensoes = `
  ${utm_source.length ? `AND lb.utm_source IN ${listSql(utm_source)}` : ""}
  ${utm_medium.length ? `AND lb.utm_medium IN ${listSql(utm_medium)}` : ""}
  ${utm_campaign.length ? `AND lb.utm_campaign IN ${listSql(utm_campaign)}` : ""}
  ${utm_content.length ? `AND lb.utm_content IN ${listSql(utm_content)}` : ""}
  ${utm_term.length ? `AND lb.utm_term IN ${listSql(utm_term)}` : ""}
`;

const filtroStatus = `
  ${status_cliente.length ? `AND status_cliente IN ${listSql(status_cliente)}` : ""}
  ${status_venda.length ? `AND venda_status IN ${listSql(status_venda)}` : ""}
`;

const leadBase = buildLeadBaseCtes({
  suffix: "_list",
  leadPeriodFilterClientes: filtroPeriodoClientes,
  leadPeriodFilterContatos: filtroPeriodoContatos,
});

const matchBlock = buildPropostasVendasCtes({
  suffix: "_list",
  leadCanonicalCte: "leads_canonical_list",
  propostaPeriodWhere,
  vendaDatavendaWhere,
  vendaStatusWhere,
});

msg.query = `
WITH
${buildContatosLookupCtes()},
${leadBase},
${matchBlock},

public_cliente_fallback_list AS (
  SELECT DISTINCT ON (pcc.lead_key)
    pcc.lead_key,
    pcc.public_cliente_id,
    pcc.pc_created_at,
    pcc.codigoproposta,
    pcc.match_rank
  FROM public_clientes_candidatos_list pcc
  ORDER BY
    pcc.lead_key,
    pcc.match_rank ASC,
    pcc.pc_created_at DESC NULLS LAST,
    pcc.public_cliente_id DESC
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
        SELECT 1
        FROM public.faturas f
        WHERE f.cliente_id = COALESCE(pc_venda.id, pc_fb.public_cliente_id)
          AND f.status_id = 6
      ) THEN 'inadimplente'
      ELSE 'ativo'
    END AS status_cliente
  FROM leads_canonical_list lb
  LEFT JOIN venda_canonica_list vc ON vc.lead_key = lb.lead_key
  LEFT JOIN public.clientes pc_venda ON pc_venda.codigoproposta = vc.codigoproposta
  LEFT JOIN public_cliente_fallback_list pc_fb
    ON pc_fb.lead_key = lb.lead_key
   AND vc.codigoproposta IS NULL
  WHERE 1=1
  ${filtroBusca}
  ${filtroUtmDimensoes}
),

filtered AS (
  SELECT *
  FROM base_rows
  WHERE 1=1
  ${filtroStatus}
),

utm_source_options AS (
  SELECT DISTINCT NULLIF(TRIM(utm_source), '') AS value FROM base_rows WHERE NULLIF(TRIM(utm_source), '') IS NOT NULL
),
utm_medium_options AS (
  SELECT DISTINCT NULLIF(TRIM(utm_medium), '') AS value FROM base_rows WHERE NULLIF(TRIM(utm_medium), '') IS NOT NULL
),
utm_campaign_options AS (
  SELECT DISTINCT NULLIF(TRIM(utm_campaign), '') AS value FROM base_rows WHERE NULLIF(TRIM(utm_campaign), '') IS NOT NULL
),
utm_content_options AS (
  SELECT DISTINCT NULLIF(TRIM(utm_content), '') AS value FROM base_rows WHERE NULLIF(TRIM(utm_content), '') IS NOT NULL
),
utm_term_options AS (
  SELECT DISTINCT NULLIF(TRIM(utm_term), '') AS value FROM base_rows WHERE NULLIF(TRIM(utm_term), '') IS NOT NULL
),
status_cliente_options AS (
  SELECT DISTINCT NULLIF(TRIM(status_cliente), '') AS value FROM base_rows WHERE NULLIF(TRIM(status_cliente), '') IS NOT NULL
),
status_venda_options AS (
  SELECT DISTINCT NULLIF(TRIM(venda_status), '') AS value FROM base_rows WHERE NULLIF(TRIM(venda_status), '') IS NOT NULL
),
paged AS (
  SELECT *
  FROM filtered
  ORDER BY lead_created_at DESC, id DESC
  LIMIT ${per_page}
  OFFSET ${offset}
)

SELECT
  json_build_object(
    'utmOptions',
      json_build_object(
        'utm_source', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM utm_source_options),
        'utm_medium', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM utm_medium_options),
        'utm_campaign', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM utm_campaign_options),
        'utm_content', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM utm_content_options),
        'utm_term', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM utm_term_options)
      ),
    'statusOptions',
      json_build_object(
        'status_cliente', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM status_cliente_options),
        'status_venda', (SELECT COALESCE(json_agg(json_build_object('label', value, 'value', value) ORDER BY value), '[]'::json) FROM status_venda_options)
      ),
    'rows',
      (
        SELECT COALESCE(
          json_agg(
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
              'status_cliente', p.status_cliente,
              'status_venda', p.venda_status
            )
            ORDER BY p.lead_created_at DESC, p.id DESC
          ),
          '[]'::json
        )
        FROM paged p
      ),
    'pagination',
      json_build_object(
        'totalItems', (SELECT COUNT(*) FROM filtered),
        'currentPage', ${page},
        'perPage', ${per_page}
      )
  ) AS content
;
`.trim();

return msg;
