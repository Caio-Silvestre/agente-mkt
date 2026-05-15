-- =============================================================================
-- Casamento consultores_lex → public.users (1:1)
-- Context: Context/consultores_lex.md
--
-- Métrica oficial de cadastro: user_id IS NOT NULL
-- Match: e-mail (case-insensitive) OU branchio_code (ambos NOT NULL no OR do branchio)
-- Executar APÓS deduplicação do lead (regra-lex-deduplicacao.sql).
-- =============================================================================

/*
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
  AND u.datacadastro::date >= to_date(:data_inicio, 'YYYY-MM-DD')
  AND u.datacadastro::date <= to_date(:data_fim, 'YYYY-MM-DD')
  ORDER BY u.id
  LIMIT 1
) u ON true
*/
