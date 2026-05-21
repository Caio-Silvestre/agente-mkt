-- =============================================================================
-- Unificação Lead Cliente: clientes + contatos exclusivos
-- Context: Context/clientes.md, clientes_contatos.md
-- =============================================================================

-- Normalização (requer f_str_numero no banco):
-- email_norm  = NULLIF(lower(trim(email)), '')
-- cpf_norm    = NULLIF(f_str_numero(cpfcnpj), '')
-- cep_num_key = cep::text || '#' || numero::text  (quando ambos NOT NULL)

-- Contatos que ainda não viraram leads.clientes:
-- SELECT ct.* FROM leads.clientes_contatos ct
-- WHERE email_norm IS NOT NULL
--   AND NOT EXISTS (
--     SELECT 1 FROM leads.clientes c
--     WHERE NULLIF(lower(trim(c.email)), '') = email_norm
--   );

-- Coorte:
-- CASE WHEN ws_channel_id IS NULL THEN 'self_sale' ELSE 'lex' END

-- Dedup (com email):
-- DISTINCT ON (email_norm) ... ORDER BY email_norm, created_at DESC, lead_key DESC
-- lead_key = 'cliente:' || id  ou  'contato:' || id
