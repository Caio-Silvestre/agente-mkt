-- =============================================================================
-- AUDITORIA KPI — atendimento período A (Lead Lex)
-- atendido | semAtendimentoPeriodo | onlyCode | atendidoCadastrou | onlyCodeCadastrou
-- Base: último lead por lead_dedup_key no período com ws_channel_id
-- =============================================================================

WITH cfg AS (
  SELECT DATE '2026-06-01' AS start_a, DATE '2026-06-30' AS end_a
),
leads_chat AS (
  SELECT DISTINCT ON (
    COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), ''))
  )
    cl.id,
    cl.created_at,
    cl.ws_channel_id,
    COALESCE(cl.only_code, false) AS only_code,
    COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), '')) AS lead_dedup_key,
    cl.email,
    cl.branchio_code
  FROM leads.consultores_lex cl
  CROSS JOIN cfg
  WHERE cl.ws_channel_id IS NOT NULL
    AND COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), '')) IS NOT NULL
    AND cl.created_at::date BETWEEN cfg.start_a AND cfg.end_a
  ORDER BY COALESCE(NULLIF(lower(trim(cl.email)), ''), NULLIF(trim(cl.branchio_code), '')),
    cl.created_at DESC, cl.id DESC
),
enriched AS (
  SELECT
    lc.*,
    EXISTS (
      SELECT 1 FROM leads.chat_messages cm
      WHERE cm.channel_id = lc.ws_channel_id
        AND cm.id_lex IS NOT NULL
        AND (
          (cm.content IS NOT NULL AND cm.content NOT IN (
            'Lead entrou no chat', 'Lead saiu do chat',
            'Consultor entrou no chat', 'Consultor saiu no chat'
          ))
          OR cm.attachment_url IS NOT NULL
        )
      LIMIT 1
    ) AS lex_interagiu,
    EXISTS (
      SELECT 1 FROM leads.chat_messages cm
      WHERE cm.channel_id = lc.ws_channel_id
        AND cm.token_cliente IS NOT NULL
        AND cm.content IS NOT NULL
        AND cm.content NOT IN (
          'Lead entrou no chat', 'Lead saiu do chat',
          'Consultor entrou no chat', 'Consultor saiu no chat'
        )
      LIMIT 1
    ) AS lead_falou,
    EXISTS (
      SELECT 1 FROM public.users u
      WHERE (
        (lc.email IS NOT NULL AND lower(u.email) = lower(lc.email))
        OR (lc.branchio_code IS NOT NULL AND u.branchio_code IS NOT NULL AND lc.branchio_code = u.branchio_code)
      )
      AND u.datacadastro::date >= lc.created_at::date
      AND u.datacadastro::date BETWEEN (SELECT start_a FROM cfg) AND (SELECT end_a FROM cfg)
    ) AS cadastrou
  FROM leads_chat lc
)
SELECT kpi, COUNT(*)::int AS valor FROM (
  SELECT 'atendido' AS kpi FROM enriched WHERE NOT only_code AND lex_interagiu
  UNION ALL SELECT 'semAtendimentoPeriodo' FROM enriched WHERE NOT only_code AND NOT lex_interagiu
  UNION ALL SELECT 'onlyCode' FROM enriched WHERE only_code AND NOT lead_falou
  UNION ALL SELECT 'atendidoCadastrou' FROM enriched WHERE NOT only_code AND lex_interagiu AND cadastrou
  UNION ALL SELECT 'onlyCodeCadastrou' FROM enriched WHERE only_code AND NOT lead_falou AND cadastrou
) t GROUP BY kpi ORDER BY kpi;
