-- A versão anterior da interface não consulta estes elementos.
-- Remove a rota nova e preserva os parâmetros e os registros de revisão.
begin;
drop function if exists public.impactos_processos();
commit;
