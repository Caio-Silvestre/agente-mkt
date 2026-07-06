-- =============================================================================
-- Chave de deduplicação — leads únicos (consultores_lex)
-- Context: Context/lex/kpis-lex-dashboard.md
--
-- Inclui leads com e-mail E leads só deeplink (sem e-mail, com branchio_code).
-- =============================================================================

-- lead_dedup_key (regra alvo para leadsUnicos e bases enriquecidas):
--
-- COALESCE(
--   NULLIF(lower(trim(cl.email)), ''),
--   NULLIF(trim(cl.branchio_code), '')
-- ) AS lead_dedup_key
--
-- WHERE lead_dedup_key IS NOT NULL
--
-- Leads sem e-mail e sem branchio_code: tratar caso a caso (ex.: id) se aparecerem.

-- email_key (legado no Node-RED — só e-mail):
-- NULLIF(lower(trim(cl.email)), '')
