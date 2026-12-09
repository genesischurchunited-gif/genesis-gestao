-- Reversão de 20261209230930_painel_genesianos_serie_filtros (série mensal e Relação filtrada do Painel de Genesianos).
-- Funções novas e somente leitura: removê-las não altera dados. painel_genesianos e listar_pessoas_campus não foram alterados.
begin;
drop function if exists public.painel_genesianos_serie(uuid);
drop function if exists public.painel_genesianos_relacao(uuid,text);
delete from supabase_migrations.schema_migrations where version='20261209230930';
commit;
-- Interface: reverter public/app.js, public/app.css e as referências de versão ao commit anterior ao rc.73
-- (sem as funções, a série mostra "Série indisponível" e o filtro da Relação volta à lista completa com aviso).
