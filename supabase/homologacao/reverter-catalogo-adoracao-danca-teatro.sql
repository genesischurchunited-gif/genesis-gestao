-- Reversão da carga de Dança e Teatro no catálogo (migração 20261208034145), somente no Homologa, em transação.
-- Só remove os dois componentes se nada os referenciar (lideranças, vínculos, funções, cursos ou outros registros);
-- se houver referência, a remoção falha pela chave estrangeira e nada é apagado.
begin;
delete from public.componentes_institucionais
 where componente_id in ('8a24f816-dd65-4dbd-b6da-632823fd86d1', '249b3975-e043-4216-a1c3-96edbef06bac');
delete from supabase_migrations.schema_migrations where version = '20261208034145';
commit;
