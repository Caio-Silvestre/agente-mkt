-- =============================================================================
-- AUDITORIA KPI — semAtendimento / emAtendimento (Lead Lex, tempo real)
-- Escopo: canais de consultores_lex.ws_channel_id
-- =============================================================================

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
        (cm.content IS NOT NULL AND cm.content NOT IN (
          'Lead entrou no chat', 'Lead saiu do chat',
          'Consultor entrou no chat', 'Consultor saiu no chat'
        ))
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
  SELECT * FROM canais_realtime WHERE tem_cliente = true
)
SELECT kpi, valor FROM (
  SELECT 'semAtendimento' AS kpi,
    COUNT(*) FILTER (WHERE NOT tem_lex AND is_online_atual IS TRUE)::int AS valor
  FROM leads_atendimento
  UNION ALL
  SELECT 'emAtendimento',
    COUNT(*) FILTER (WHERE tem_lex AND is_online_atual IS TRUE)::int
  FROM leads_atendimento
) x;
