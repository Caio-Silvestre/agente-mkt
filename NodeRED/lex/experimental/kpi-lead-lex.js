/**
 * Node-RED — Function node: KPI Lead Lex (consultores_lex) v2
 * LOCAL: NodeRED/lex/experimental/ — NÃO DEPLOYAR até validar paridade com DBeaver.
 * Ver: docs/checklist-paridade.md, SQL/lex/dash-kpis-lex-dbeaver-resumo.sql
 * SCRIPT AUTOCONTIDO — cole este arquivo inteiro no function node.
 *
 * VARIANTE A: cadastrou alinha cadastroRealizado (filtro u.datacadastro no período A).
 * Vendas: âncora propostas.datavenda (alinhado a KPI Cliente v2).
 * Dedup: lead_dedup_key = COALESCE(email, branchio_code), último registro DESC.
 */

// ─── SQL builders ───────────────────────────────────────────────────────────

const MENSAGENS_SISTEMA_CHAT = [
  "Lead entrou no chat",
  "Lead saiu do chat",
  "Consultor entrou no chat",
  "Consultor saiu no chat",
];

const MENSAGENS_SISTEMA_SQL = MENSAGENS_SISTEMA_CHAT.map((m) => `'${m}'`).join(", ");

const HISTORICO_INICIO = "2025-09-01";

const LEAD_DEDUP_KEY_EXPR = `COALESCE(
  NULLIF(lower(trim(cl.email)), ''),
  NULLIF(trim(cl.branchio_code), '')
)`;

function buildDateFilter(alias, from, to) {
  if (!from || !to) return "";
  return `
    AND ${alias}.created_at::date >= to_date('${from}', 'YYYY-MM-DD')
    AND ${alias}.created_at::date <= to_date('${to}', 'YYYY-MM-DD')`;
}

function buildExprDateFilter(expr, from, to) {
  if (!from || !to) return "";
  return `
    AND (${expr})::date >= to_date('${from}', 'YYYY-MM-DD')
    AND (${expr})::date <= to_date('${to}', 'YYYY-MM-DD')`;
}

function buildVendaDatavendaPeriodWhere(from, to) {
  if (!from || !to) return "";
  return `
    AND p.datavenda::date >= to_date('${from}', 'YYYY-MM-DD')
    AND p.datavenda::date <= to_date('${to}', 'YYYY-MM-DD')`;
}

function buildJoinUsuarioLateral(filtroUsers) {
  return `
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
  ${filtroUsers}
  ORDER BY u.id
  LIMIT 1
) u ON true`;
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

function buildLeadFalouExists(channelRef) {
  return `EXISTS (
    SELECT 1
    FROM leads.chat_messages cm
    WHERE cm.channel_id = ${channelRef}
      AND cm.id_lex IS NULL
      AND cm.token_cliente IS NOT NULL
      AND cm.content IS NOT NULL
      AND cm.content NOT IN (${MENSAGENS_SISTEMA_SQL})
    LIMIT 1
  )`;
}

function buildLexVendendoExists(userCodigoRef, leadCreatedAtRef) {
  return `EXISTS (
    SELECT 1
    FROM public.vendas v
    INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
    WHERE v.codigovendedor = ${userCodigoRef}
      AND p.datavenda IS NOT NULL
      AND p.datavenda::date >= ${leadCreatedAtRef}
      AND v.status IS NOT NULL
      AND v.status NOT ILIKE '%CANCEL%'
    LIMIT 1
  )`;
}

function buildChatRealtimeCtes() {
  return `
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
        (cm.content IS NOT NULL AND cm.content NOT IN (${MENSAGENS_SISTEMA_SQL}))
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
)`;
}

function buildVendasPeriodoCte(suffix, datavendaWhere) {
  return `
vendas_periodo${suffix} AS (
  SELECT
    v.codigoproposta,
    v.status,
    v.codigovendedor,
    p.datavenda AS data_venda_efetiva
  FROM public.vendas v
  INNER JOIN public.propostas p ON p.codigoproposta = v.codigoproposta
  WHERE v.codigoproposta IS NOT NULL
    AND p.datavenda IS NOT NULL
    ${datavendaWhere}
)`;
}

function buildFunilPeriodCtes(opts) {
  const {
    suffix,
    leadFilter,
    usersFilter,
    poolLeadFilter,
    usersHistoricoFilter,
    datavendaWhere,
  } = opts;
  const dk = LEAD_DEDUP_KEY_EXPR;

  return `
base${suffix} AS (
  SELECT DISTINCT ON (${dk})
    cl.*
  FROM leads.consultores_lex cl
  WHERE ${dk} IS NOT NULL
  ${leadFilter}
  ORDER BY ${dk}, cl.created_at DESC, cl.id DESC
),
base${suffix}_enriched AS (
  SELECT
    ${dk} AS lead_dedup_key,
    cl.created_at::date AS lead_created_at,
    u.id AS user_id,
    u.codigo AS user_codigo,
    u.superior_imediato AS user_superior_imediato,
    COALESCE(cl.download_app, false) AS download_app
  FROM base${suffix} cl
  ${buildJoinUsuarioLateral(usersFilter)}
),
leads_pool${suffix} AS (
  SELECT DISTINCT ON (${dk})
    cl.*
  FROM leads.consultores_lex cl
  WHERE ${dk} IS NOT NULL
  ${poolLeadFilter}
  ORDER BY ${dk}, cl.created_at DESC, cl.id DESC
),
leads_pool${suffix}_enriched AS (
  SELECT
    ${dk} AS lead_dedup_key,
    cl.created_at::date AS lead_created_at,
    u.id AS user_id,
    u.codigo AS user_codigo
  FROM leads_pool${suffix} cl
  ${buildJoinUsuarioLateral(usersHistoricoFilter)}
),
${buildVendasPeriodoCte(suffix, datavendaWhere)}`;
}

function buildAtendimentoPeriodoCtes(leadFilter, usersPeriodFilter) {
  const dk = LEAD_DEDUP_KEY_EXPR;
  const lexInteragiu = buildLexInteragiuExists("lp.channel_id");
  const leadFalou = buildLeadFalouExists("lp.channel_id");

  return `
leads_periodo_a_chats AS (
  SELECT DISTINCT ON (${dk})
    ${dk} AS lead_dedup_key,
    cl.ws_channel_id AS channel_id,
    COALESCE(cl.only_code, false) AS only_code,
    cl.created_at AS lead_created_at,
    cl.email AS lead_email,
    cl.branchio_code AS lead_branchio_code
  FROM leads.consultores_lex cl
  WHERE ${dk} IS NOT NULL
    AND cl.ws_channel_id IS NOT NULL
  ${leadFilter}
  ORDER BY ${dk}, cl.created_at DESC, cl.id DESC
),
leads_periodo_a_chats_enriched AS (
  SELECT
    lp.lead_dedup_key,
    lp.channel_id,
    lp.only_code,
    ${lexInteragiu} AS lex_interagiu,
    ${leadFalou} AS lead_falou,
    EXISTS (
      SELECT 1
      FROM public.users u
      WHERE u.datacadastro IS NOT NULL
        AND u.datacadastro::date >= lp.lead_created_at::date
        ${usersPeriodFilter}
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
)`;
}

function buildPeriodoKpiJson(suffix, totalLeadsFilter) {
  const b = `base${suffix}_enriched`;
  const pool = `leads_pool${suffix}_enriched`;
  const vp = `vendas_periodo${suffix}`;
  const lexVendendo = buildLexVendendoExists("b.user_codigo", "b.lead_created_at");

  return `json_build_object(
  'totalLeads', (SELECT COUNT(*)::int FROM leads.consultores_lex cl WHERE 1=1 ${totalLeadsFilter}),
  'leadsUnicos', (SELECT COUNT(*)::int FROM ${b}),
  'baixaramApp', (
    SELECT COUNT(*)::int FROM ${b} b
    WHERE (b.download_app IS TRUE OR b.user_id IS NOT NULL)
  ),
  'cadastroRealizado', (SELECT COUNT(*)::int FROM ${b} b WHERE b.user_id IS NOT NULL),
  'lexAtribuidosGestor', (
    SELECT COUNT(*)::int FROM ${b} b
    WHERE b.user_id IS NOT NULL
      AND COALESCE(b.user_superior_imediato, 'Lex00000') <> 'Lex00000'
  ),
  'lexVendendo', (
    SELECT COUNT(*)::int
    FROM ${b} b
    WHERE b.user_id IS NOT NULL
      AND b.user_codigo IS NOT NULL
      AND ${lexVendendo}
  ),
  'vendasDeLeads', (
    SELECT COUNT(DISTINCT vp.codigoproposta)::int
    FROM ${vp} vp
    WHERE vp.status IS NOT NULL
      AND vp.status NOT ILIKE '%CANCEL%'
      AND EXISTS (
        SELECT 1
        FROM ${pool} b
        WHERE b.user_id IS NOT NULL
          AND b.user_codigo IS NOT NULL
          AND vp.codigovendedor = b.user_codigo
          AND vp.data_venda_efetiva::date >= b.lead_created_at
        LIMIT 1
      )
  )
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

const filtroPeriodoA_cl = buildDateFilter("cl", startDate, endDate);
const filtroPeriodoB_cl = buildDateFilter("cl", startDate2, endDate2);

const filtroPeriodoAUsers = buildExprDateFilter("u.datacadastro", startDate, endDate);
const filtroPeriodoBUsers = buildExprDateFilter("u.datacadastro", startDate2, endDate2);
const filtroUsersDia = `
  AND u.datacadastro::date = CURRENT_DATE`;

const filtroLeadsHistoricoAteA = endDate
  ? `
    AND cl.created_at::date >= to_date('${HISTORICO_INICIO}', 'YYYY-MM-DD')
    AND cl.created_at::date <= to_date('${endDate}', 'YYYY-MM-DD')`
  : "";
const filtroLeadsHistoricoAteB = endDate2
  ? `
    AND cl.created_at::date >= to_date('${HISTORICO_INICIO}', 'YYYY-MM-DD')
    AND cl.created_at::date <= to_date('${endDate2}', 'YYYY-MM-DD')`
  : "";
const filtroLeadsHistoricoAteDia = `
  AND cl.created_at::date >= to_date('${HISTORICO_INICIO}', 'YYYY-MM-DD')
  AND cl.created_at::date <= CURRENT_DATE`;

const filtroUsersHistoricoAteA = endDate
  ? `
    AND u.datacadastro::date >= to_date('${HISTORICO_INICIO}', 'YYYY-MM-DD')
    AND u.datacadastro::date <= to_date('${endDate}', 'YYYY-MM-DD')`
  : "";
const filtroUsersHistoricoAteB = endDate2
  ? `
    AND u.datacadastro::date >= to_date('${HISTORICO_INICIO}', 'YYYY-MM-DD')
    AND u.datacadastro::date <= to_date('${endDate2}', 'YYYY-MM-DD')`
  : "";
const filtroUsersHistoricoAteDia = `
  AND u.datacadastro::date >= to_date('${HISTORICO_INICIO}', 'YYYY-MM-DD')
  AND u.datacadastro::date <= CURRENT_DATE`;

const filtroDia_cl = `
  AND cl.created_at::date = CURRENT_DATE`;

const vendaWhereA = buildVendaDatavendaPeriodWhere(startDate, endDate);
const vendaWhereB = hasPeriodoB ? buildVendaDatavendaPeriodWhere(startDate2, endDate2) : "";
const vendaWhereDia = `
    AND p.datavenda::date = CURRENT_DATE`;

const periodBlocks = [];

if (hasPeriodoA) {
  periodBlocks.push(
    buildFunilPeriodCtes({
      suffix: "_a",
      leadFilter: filtroPeriodoA_cl,
      usersFilter: filtroPeriodoAUsers,
      poolLeadFilter: filtroLeadsHistoricoAteA,
      usersHistoricoFilter: filtroUsersHistoricoAteA,
      datavendaWhere: vendaWhereA,
    })
  );
}

if (hasPeriodoB) {
  periodBlocks.push(
    buildFunilPeriodCtes({
      suffix: "_b",
      leadFilter: filtroPeriodoB_cl,
      usersFilter: filtroPeriodoBUsers,
      poolLeadFilter: filtroLeadsHistoricoAteB,
      usersHistoricoFilter: filtroUsersHistoricoAteB,
      datavendaWhere: vendaWhereB,
    })
  );
}

periodBlocks.push(
  buildFunilPeriodCtes({
    suffix: "_dia",
    leadFilter: filtroDia_cl,
    usersFilter: filtroUsersDia,
    poolLeadFilter: filtroLeadsHistoricoAteDia,
    usersHistoricoFilter: filtroUsersHistoricoAteDia,
    datavendaWhere: vendaWhereDia,
  })
);

const atendimentoBlock = hasPeriodoA
  ? `,${buildAtendimentoPeriodoCtes(filtroPeriodoA_cl, filtroPeriodoAUsers)}`
  : "";

msg.query = `
WITH
${buildChatRealtimeCtes()}
${periodBlocks.map((b) => `,${b.trim()}`).join("")}
${atendimentoBlock}

SELECT
  json_build_object(
    'periodoA', ${hasPeriodoA ? buildPeriodoKpiJson("_a", filtroPeriodoA_cl) : "NULL"},
    'periodoB', ${hasPeriodoB ? buildPeriodoKpiJson("_b", filtroPeriodoB_cl) : "NULL"},
    'numerosDia', ${buildPeriodoKpiJson("_dia", filtroDia_cl)},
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
;
`.trim();

return msg;
