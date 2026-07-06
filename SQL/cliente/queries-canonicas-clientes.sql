-- =============================================================================
-- Queries canônicas — Lead Cliente
-- Context: Context/queries-canonicas-clientes.md
-- =============================================================================

-- Q1 — Tempo: lead cliente → data da venda (proposta)
-- Ancora: leads.clientes.created_at (ou lead canônico após dedup)
-- Fim: propostas.datavenda (conforme negócio) OU MIN(vendas.created_at)
--
-- SELECT
--   l.lead_key,
--   l.created_at AS lead_created_at,
--   p.datavenda,
--   EXTRACT(EPOCH FROM (p.datavenda - l.created_at)) / 86400.0 AS dias_lead_ate_venda
-- FROM leads_canonical l
-- JOIN proposta_canonica pc ON pc.lead_key = l.lead_key
-- JOIN public.propostas p ON p.id = pc.proposta_id
-- WHERE p.datavenda IS NOT NULL
--   AND p.datavenda >= l.created_at;

-- Q2 — Tempo: lead → 1ª proposta (MIN propostas.created_at após match)
-- Usar mesma lógica de match_rank do dash

-- Q3 — Venda liberada do lead
-- propostas.venda = true AND vendas.status IN ('LIBERADA','LIBERADO')
-- Excluir ILIKE '%CANCEL%'

-- Q4 — Venda do lead foi feita por Lex que veio de Lead Lex?
-- vendas.codigovendedor = users.codigo
-- LEFT JOIN leads.consultores_lex cl ON match email ou branchio_code em users
-- (u.codigo = v.codigovendedor → existe consultores_lex?)

/*
SELECT
  v.codigovenda,
  v.codigovendedor,
  (cl.id IS NOT NULL) AS vendedor_foi_lead_lex
FROM public.vendas v
JOIN public.users u ON u.codigo = v.codigovendedor
LEFT JOIN leads.consultores_lex cl ON (
  (cl.email IS NOT NULL AND lower(cl.email) = lower(u.email))
  OR (cl.branchio_code IS NOT NULL AND cl.branchio_code = u.branchio_code)
)
WHERE v.codigoproposta = :codigoproposta;
*/
