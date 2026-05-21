-- =============================================================================
-- Escopo chat_messages — nunca consultar sem tabela de origem do funil
-- Context: Context/chat_messages.md
-- =============================================================================

-- Funil LEX
-- FROM leads.consultores_lex cl
-- INNER JOIN leads.chat_messages cm ON cm.channel_id = cl.ws_channel_id
-- WHERE cl.ws_channel_id IS NOT NULL;

-- Funil CLIENTE (cohorte lex) — NÃO usar clientes_contatos (sem chat)
-- FROM leads.clientes c
-- INNER JOIN leads.chat_messages cm ON cm.channel_id = c.ws_channel_id
-- WHERE c.ws_channel_id IS NOT NULL;
