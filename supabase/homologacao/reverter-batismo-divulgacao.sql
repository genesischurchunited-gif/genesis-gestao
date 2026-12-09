-- Reversão de DIR-BATISMO-DIVULGACAO-FINAL-20261209 (migrações 20261209220353, 20261209220519 e 20261209220644). Somente homologação.
-- Preserva dados: o histórico de avisos é renomeado (não apagado) e os alertas internos já entregues permanecem,
-- por isso o tipo 'batismo_turma' continua aceito em alertas_internos. Executar como uma transação.
begin;
drop trigger if exists batismo_turma_cancelada on genesis_private.curso_edicoes;
drop trigger if exists batismo_atividade_remarcada on genesis_private.agenda_atividades;
drop trigger if exists batismo_ocorrencia_remarcada on genesis_private.agenda_revisoes_ocorrencia;
drop function if exists public.batismo_turma_divulgar(uuid,uuid,uuid);
drop function if exists public.batismo_avisos_meus();
drop function if exists genesis_private.batismo_turma_cancelada();
drop function if exists genesis_private.batismo_atividade_remarcada();
drop function if exists genesis_private.batismo_ocorrencia_remarcada();
drop function if exists genesis_private.batismo_turma_remarcada(uuid);
drop function if exists genesis_private.batismo_turma_avisar(uuid,text);
drop function if exists genesis_private.batismo_turma_alvos(uuid,text);
drop function if exists genesis_private.batismo_destinatario(uuid);
-- batismo_contexto volta à versão da 20261209175724 (sem divulgação) antes de remover a função de conteúdo.
create or replace function public.batismo_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.connect_pessoa(); v_lider boolean; v_admin boolean; v_papeis text[];
begin
  if v_pessoa is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then return '{}'::jsonb; end if;
  v_lider:=genesis_private.batismo_lider(campus);
  v_admin:=coalesce(genesis_private.pessoas_admin(campus),false);
  v_papeis:=genesis_private.batismo_papeis_aprovacao(campus);
  if not (v_lider or v_admin or cardinality(v_papeis)>0) then return '{}'::jsonb; end if;
  return jsonb_build_object('papel',case when v_lider then 'lider' when v_admin then 'admin' else 'aprovador' end,'lider',v_lider,'admin',v_admin,'pessoa',v_pessoa,
    'secretaria','secretaria'=any(v_papeis),'aprovacao',to_jsonb(v_papeis),
    'cursos',coalesce((select jsonb_agg(jsonb_build_object('curso_id',k.curso_id,'titulo',k.titulo,
        'curriculos',(select coalesce(jsonb_agg(jsonb_build_object('curriculo_id',cu.curriculo_id,'versao',cu.versao,'aulas',cardinality(cu.chaves),'chaves',to_jsonb(cu.chaves),
            'definido_em',cu.definido_em) order by cu.versao desc),'[]'::jsonb) from genesis_private.batismo_curriculos cu where cu.curso_id=k.curso_id),
        'turmas',(select coalesce(jsonb_agg(jsonb_build_object('edicao_id',e.edicao_id,'identificacao',e.identificacao,'situacao',e.situacao,
            'aulas',(select coalesce(jsonb_agg(jsonb_build_object('aula_id',au.aula_id,'ordem',au.ordem,'titulo',au.titulo,'chave',au.chave) order by au.ordem),'[]'::jsonb)
              from genesis_private.curso_aulas au where au.edicao_id=e.edicao_id and au.removida_em is null)) order by e.criado_em desc),'[]'::jsonb)
          from genesis_private.curso_edicoes e where e.curso_id=k.curso_id and e.campus_id=campus)) order by k.titulo)
      from genesis_private.cursos k where k.componente_id=genesis_private.batismo_componente() and k.ativo),'[]'::jsonb),
    'celebracoes',coalesce((select jsonb_agg(jsonb_build_object('celebracao_id',ce.celebracao_id,'inicio',ce.inicio_local,'fim',ce.fim_local,'local',ce.local,
        'situacao',ce.situacao,'versao',ce.versao,'candidatos',(select count(*) from genesis_private.batismo_candidatos k where k.celebracao_id=ce.celebracao_id),
        'pastores',(select coalesce(jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',x.nome) order by x.nome),'[]'::jsonb)
          from genesis_private.batismo_celebracao_pastores p join public.pessoas x using(pessoa_id) where p.celebracao_id=ce.celebracao_id)) order by ce.inicio_local desc)
      from genesis_private.batismo_celebracoes ce where ce.campus_id=campus and (ce.situacao='agendada' or ce.inicio_local>=(statement_timestamp()-interval '90 days')::timestamp)),'[]'::jsonb),
    'pastores',coalesce((select jsonb_agg(distinct jsonb_build_object('pessoa_id',e.pessoa_id,'nome',x.nome))
      from genesis_private.pastoral_equipe e join public.pessoas x using(pessoa_id) where e.campus_id=campus and e.papel='pastor' and e.fim_em is null),'[]'::jsonb));
end $$;
drop function if exists genesis_private.batismo_turma_conteudo(uuid);
drop function if exists genesis_private.batismo_turma(uuid);
alter table if exists genesis_private.batismo_turma_avisos rename to batismo_turma_avisos_revertido;
alter index if exists genesis_private.batismo_turma_divulgacao_unica rename to batismo_turma_divulgacao_unica_revertido;
alter index if exists genesis_private.batismo_turma_avisos_edicao_id_registrado_em_idx rename to batismo_turma_avisos_revertido_edicao_idx;
delete from supabase_migrations.schema_migrations where version in ('20261209220353','20261209220519','20261209220644');
commit;
