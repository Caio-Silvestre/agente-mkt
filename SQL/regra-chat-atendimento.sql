-- =============================================================================
-- Atendimento e presença — chat_messages
-- Context: Context/chat_messages.md
-- Sempre combinar com regra-chat-escopo.sql (partir de consultores_lex ou clientes)
-- =============================================================================

-- Mensagens de sistema (não são conversa)
-- 'Lead entrou no chat', 'Lead saiu do chat',
-- 'Consultor entrou no chat', 'Consultor saiu no chat'

-- Lead falou
-- cm.token_cliente IS NOT NULL
-- AND cm.content IS NOT NULL
-- AND cm.content NOT IN (...)

-- Lex atendeu de verdade (não basta "Consultor entrou")
-- cm.id_lex IS NOT NULL
-- AND (
--   (cm.content IS NOT NULL AND cm.content NOT IN (...))
--   OR cm.attachment_url IS NOT NULL
-- )

-- Legado KPI: teve_lex com só id_lex IS NOT NULL — incorreto para "atendido"
