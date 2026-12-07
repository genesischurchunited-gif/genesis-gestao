-- Reversão do A16-15 (Zeladoria · Limpeza ordinária) no Homologa. Migração 20261207215944.
-- Executar somente no projeto de homologação, em transação. Remove as equipes de limpeza (dados fictícios de homologação),
-- as séries da Agenda criadas por elas, com revisões, avisos e compromissos dessas ocorrências, e o tipo de Agenda "Limpeza".
begin;
drop function public.zeladoria_limpeza_equipe_salvar(uuid,uuid,uuid,text,uuid[]);
drop function public.zeladoria_limpeza_programar(uuid,uuid,uuid,timestamp,timestamp,text,integer,date);
drop function public.zeladoria_limpeza_ocorrencia(uuid,uuid,uuid,uuid,date,timestamp,timestamp,boolean,text);
drop function public.zeladoria_limpeza_participante(uuid,uuid,uuid,uuid,boolean);
drop function public.zeladoria_limpeza_lider(uuid,uuid,uuid,uuid);
drop function public.zeladoria_limpeza_encerrar(uuid,uuid,uuid,text);
drop function public.zeladoria_limpeza_pessoas(uuid,text);
drop function public.zeladoria_limpeza(uuid);
drop function public.zeladoria_limpeza_minha();
drop function genesis_private.zeladoria_limpeza_composicao(uuid,timestamptz);
drop function genesis_private.zeladoria_limpeza_exigir_gestor(uuid);
drop function genesis_private.zeladoria_limpeza_equipe_ativa(uuid,uuid);
drop function genesis_private.zeladoria_limpeza_cortar_serie(uuid,timestamp);
drop function genesis_private.zeladoria_limpeza_ocorrencias(uuid,date,date);
drop function genesis_private.zeladoria_limpeza_menor(uuid);

create temporary table reverter_limpeza_atividades on commit drop as select atividade_id from genesis_private.zeladoria_limpeza_series;
delete from genesis_private.agenda_avisos v where v.ocorrencia_id in (select md5('agenda:' || a.atividade_id || ':' || r.data_original)::uuid
  from reverter_limpeza_atividades a join genesis_private.agenda_revisoes_ocorrencia r using (atividade_id));
delete from genesis_private.agenda_compromissos c where c.atividade_id in (select atividade_id from reverter_limpeza_atividades);
delete from genesis_private.agenda_revisoes_ocorrencia r where r.atividade_id in (select atividade_id from reverter_limpeza_atividades);
drop table genesis_private.zeladoria_limpeza_series;
delete from genesis_private.agenda_atividades a where a.atividade_id in (select atividade_id from reverter_limpeza_atividades);
delete from genesis_private.agenda_tipos t where t.referencia = 'zeladoria_limpeza'
  and not exists(select 1 from genesis_private.agenda_atividades a where a.tipo_id = t.tipo_id);

drop table genesis_private.zeladoria_limpeza_lideres;
drop table genesis_private.zeladoria_limpeza_membros;
drop table genesis_private.zeladoria_limpeza_ambientes;
drop table genesis_private.zeladoria_limpeza_equipes;

delete from supabase_migrations.schema_migrations where version = '20261207215944';
commit;
