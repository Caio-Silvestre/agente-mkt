-- =============================================================================
-- AUDITORIA KPI — sem_atendimento / em_atendimento (Lead Cliente, tempo real)
-- Escopo: canais de leads.clientes.ws_channel_id
-- =============================================================================

WITH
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
)
SELECT kpi, valor FROM (
  SELECT 'sem_atendimento' AS kpi,
    COUNT(*) FILTER (WHERE NOT tem_lex AND is_online_atual IS TRUE)::int AS valor
  FROM leads_atendimento
  UNION ALL
  SELECT 'em_atendimento',
    COUNT(*) FILTER (WHERE tem_lex AND is_online_atual IS TRUE)::int
  FROM leads_atendimento
) x;
