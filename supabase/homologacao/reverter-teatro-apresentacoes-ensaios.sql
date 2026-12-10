-- Reversão do Teatro V01 · apresentações, elenco e ensaios de Dança/Teatro (migração 20261210000731), somente homologação.
-- Executar em transação e conferir antes do COMMIT. Interrompe se houver apresentação, elenco, convocação explícita ou ensaio
-- com apresentação/local externo (dados fictícios): limpe-os antes, cancelando pela tela ou pelas RPCs, para preservar a Agenda.
-- Restaura ensaio_salvar, ensaios_painel, meus_ensaios e ensaio_convocados do Worship B5b (20261206165906). Mantém o tipo de Agenda
-- 'apresentacao' já criado (catálogo do campus, sem efeito sem as RPCs) e todo o histórico de auditoria.
begin;
do $$
begin
  if exists(select 1 from genesis_private.apresentacoes) or exists(select 1 from genesis_private.apresentacao_elenco)
     or exists(select 1 from genesis_private.ensaio_convocacoes)
     or exists(select 1 from genesis_private.ensaios where apresentacao_id is not null or local_externo is not null) then
    raise exception 'Há dados do Teatro V01 em homologação; trate-os antes de reverter';
  end if;
  if exists(select 1 from genesis_private.ensaios e where exists(select 1 from public.componentes_institucionais c
      where c.componente_id=any(e.componentes) and c.codigo in ('danca','teatro'))) then
    raise exception 'Há ensaios de Dança ou Teatro; cancele e remova-os antes de reverter';
  end if;
end $$;

drop function public.apresentacao_salvar(uuid,uuid,jsonb), public.apresentacao_cancelar(uuid,uuid,text),
  public.apresentacao_elenco_definir(uuid,uuid,uuid[],integer), public.teatro_painel(uuid), public.minhas_apresentacoes();

create or replace function genesis_private.ensaio_convocados(alvo uuid)
 returns setof uuid language sql stable security definer set search_path to ''
as $function$
  select distinct d.pessoa_id from genesis_private.ensaios e join genesis_private.escala_designacoes d
      on d.ocorrencia_id=e.culto_ocorrencia and d.campus_id=e.campus_id and d.componente_id=any(e.componentes)
    where e.ensaio_id=alvo and e.culto_ocorrencia is not null and d.publicada_em is not null and d.removida_em is null
      and d.resposta is distinct from 'recusada'
  union
  select distinct v.pessoa_id from genesis_private.ensaios e join genesis_private.ministerio_vinculos v
      on v.campus_id=e.campus_id and v.componente_id=any(e.componentes)
    where e.ensaio_id=alvo and e.culto_ocorrencia is null and v.inicio_em<=statement_timestamp() and (v.fim_em is null or v.fim_em>statement_timestamp())
$function$;

create or replace function public.ensaio_salvar(op uuid, campus uuid, dados jsonb)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare v_comps uuid[]; v_vocal uuid; v_lider boolean; v_cond boolean; v_id uuid; v_fuso text; v_ini timestamp; v_fim timestamp; v_freq text:=coalesce(dados->>'frequencia','unica');
  v_lim date:=nullif(dados->>'limite_dia','')::date; v_culto uuid:=nullif(dados->>'culto_ocorrencia','')::uuid; v_cdia date:=nullif(dados->>'culto_dia','')::date;
  v_espaco uuid:=nullif(dados->>'espaco_id','')::uuid; v_item jsonb; v_titulo text; cmd jsonb:=jsonb_build_array(campus,dados);
begin
  select array_agg(c.componente_id order by c.codigo) into v_comps from public.componentes_institucionais c
    where c.codigo in (select jsonb_array_elements_text(coalesce(dados->'componentes','[]'::jsonb))) and c.codigo in ('worship_vocal','worship_instrumental');
  select c.componente_id into strict v_vocal from public.componentes_institucionais c where c.codigo='worship_vocal';
  if v_comps is null or cardinality(v_comps)<>jsonb_array_length(dados->'componentes') then
    raise exception 'Escolha o Worship Vocal, o Instrumental ou os dois' using errcode='22023';
  end if;
  v_lider:=genesis_private.ensaio_lider(campus,v_comps);
  v_cond:=not v_lider and v_culto is not null and v_vocal=any(v_comps) and genesis_private.repertorio_condutor(campus,v_culto);
  if not (v_lider or v_cond) then raise exception 'Ensaio indisponível' using errcode='42501'; end if;
  v_id:=genesis_private.iniciar('ensaio_salvar',op,cmd);
  if v_id is not null then return v_id; end if;
  select c.fuso_iana into strict v_fuso from public.campus c where c.campus_id=campus;
  if coalesce(dados->>'inicio','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' or coalesce(dados->>'fim','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' then
    raise exception 'Informe a data e os horários do ensaio' using errcode='22023';
  end if;
  v_ini:=(dados->>'inicio')::timestamp; v_fim:=(dados->>'fim')::timestamp;
  if v_fim<=v_ini or v_fim-v_ini>interval '12 hours' or (v_ini at time zone v_fuso)<=statement_timestamp() then
    raise exception 'O ensaio precisa ser futuro, com término depois do início e no máximo 12 horas' using errcode='22023';
  end if;
  if v_freq='unica' then v_lim:=null;
  elsif v_freq='semanal' then
    if v_culto is not null then raise exception 'Ensaio vinculado a um culto é único; use a recorrência para ensaios sem culto' using errcode='22023'; end if;
    if v_lim is null or v_lim<v_ini::date+7 or v_lim>v_ini::date+182 then
      raise exception 'Na recorrência semanal, informe a data final entre 1 semana e 26 semanas após o primeiro ensaio' using errcode='22023';
    end if;
  else raise exception 'Recorrência inválida' using errcode='22023'; end if;
  if v_culto is not null then
    v_item:=genesis_private.agenda_resolver(campus,v_culto,v_cdia);
    if v_item is null or v_item->>'estado' in ('cancelada','realizada') then raise exception 'Culto indisponível' using errcode='22023'; end if;
    if (v_ini at time zone v_fuso)>=(v_item->>'inicio_utc')::timestamptz then raise exception 'O ensaio precisa acontecer antes do culto' using errcode='22023'; end if;
  end if;
  if v_espaco is not null and not exists(select 1 from genesis_private.igrejas_espacos s where s.espaco_id=v_espaco and s.campus_id=campus and s.ativo) then
    raise exception 'Espaço indisponível neste campus' using errcode='22023';
  end if;
  v_titulo:=coalesce(nullif(btrim(dados->>'titulo'),''),case when cardinality(v_comps)=2 then 'Worship conjunto' when v_comps[1]=v_vocal then 'Worship Vocal' else 'Worship Instrumental' end);
  insert into genesis_private.ensaios(campus_id,componentes,culto_ocorrencia,culto_dia,culto_titulo,titulo,observacoes,espaco_id,inicio_local,fim_local,frequencia,limite_dia,estado,proposto_por)
    values(campus,v_comps,v_culto,v_cdia,v_item->>'titulo',v_titulo,nullif(btrim(dados->>'observacoes'),''),v_espaco,v_ini,v_fim,v_freq,v_lim,'proposto',genesis_private.ator())
    returning ensaio_id into v_id;
  if v_lider then perform genesis_private.ensaio_materializar(v_id); end if;
  perform genesis_private.auditar('ensaio_salvar',op,cmd,'ensaio',v_id,campus,null);
  return v_id;
end $function$;

create or replace function public.ensaios_painel(campus uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_hom boolean:=genesis_private.repertorio_homologador(campus); v_fuso text; v_hoje date; v_comps jsonb;
begin
  select coalesce(jsonb_agg(jsonb_build_object('codigo',c.codigo,'nome',c.nome) order by c.codigo),'[]'::jsonb) into v_comps
    from public.componentes_institucionais c where c.codigo in ('worship_vocal','worship_instrumental') and genesis_private.escala_editor(campus,c.componente_id);
  if jsonb_array_length(v_comps)=0 and not v_hom then raise exception 'Ensaios indisponíveis' using errcode='42501'; end if;
  select c.fuso_iana into strict v_fuso from public.campus c where c.campus_id=campus;
  v_hoje:=(statement_timestamp() at time zone v_fuso)::date;
  return jsonb_build_object('pode_homologar',v_hom,'componentes',v_comps,
    'espacos',coalesce((select jsonb_agg(jsonb_build_object('id',s.espaco_id,'nome',s.nome,'compartilhavel',s.compartilhavel) order by s.nome)
      from genesis_private.igrejas_espacos s where s.campus_id=campus and s.ativo),'[]'::jsonb),
    'ensaios',coalesce((select jsonb_agg(jsonb_build_object('ensaio_id',e.ensaio_id,'titulo',e.titulo,'estado',e.estado,
        'ministerios',(select jsonb_agg(c.nome order by c.codigo) from public.componentes_institucionais c where c.componente_id=any(e.componentes)),
        'culto',case when e.culto_ocorrencia is null then null else jsonb_build_object('id',e.culto_ocorrencia,'dia',e.culto_dia,'titulo',e.culto_titulo) end,
        'local',(select s.nome from genesis_private.igrejas_espacos s where s.espaco_id=e.espaco_id),
        'inicio_local',e.inicio_local,'fim_local',e.fim_local,'frequencia',e.frequencia,'limite_dia',e.limite_dia,'observacoes',e.observacoes,
        'proposto_por',(select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id=e.proposto_por),
        'homologado_por',(select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id=e.homologado_por),
        'motivo',e.motivo_encerramento,
        'pode_homologar',e.estado='proposto' and v_hom,
        'pode_cancelar',e.estado in ('proposto','homologado') and genesis_private.ensaio_lider(campus,e.componentes),
        'convocados',(select count(*) from genesis_private.ensaio_convocados(e.ensaio_id)),
        'datas',case when e.estado<>'homologado' then '[]'::jsonb else coalesce((select jsonb_agg(jsonb_build_object('dia',d.d,
            'pode_registrar',d.d<=v_hoje and genesis_private.ensaio_lider(campus,e.componentes),
            'pessoas',(select coalesce(jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',p.nome,'justificativa',f.justificativa,'presenca',f.presenca) order by p.nome),'[]'::jsonb)
              from genesis_private.ensaio_convocados(e.ensaio_id) cv join public.pessoas p on p.pessoa_id=cv
              left join genesis_private.ensaio_frequencia f on f.ensaio_id=e.ensaio_id and f.data_ensaio=d.d and f.pessoa_id=cv)) order by d.d)
          from (select x d from genesis_private.ensaio_datas(e.inicio_local,e.frequencia,e.limite_dia) x where x>=v_hoje-14 order by x limit 6) d),'[]'::jsonb) end
      ) order by e.inicio_local)
      from genesis_private.ensaios e where e.campus_id=campus
        and (genesis_private.ensaio_lider(campus,e.componentes) or (v_hom and e.estado='proposto'))
        and coalesce(e.limite_dia,e.inicio_local::date)>=v_hoje-14),'[]'::jsonb));
end $function$;

create or replace function public.meus_ensaios()
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_pessoa uuid:=genesis_private.curso_pessoa(); v_ator uuid:=genesis_private.ator();
begin
  if v_pessoa is null then raise exception 'Sessão indisponível' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(x order by x->>'inicio_local') from (
    select jsonb_build_object('ensaio_id',e.ensaio_id,'dia',d,'titulo',e.titulo,'estado',e.estado,'campus_id',e.campus_id,'campus',c.nome,
      'inicio_local',d+e.inicio_local::time,'fim_local',d+e.fim_local::time,'observacoes',e.observacoes,
      'local',(select s.nome from genesis_private.igrejas_espacos s where s.espaco_id=e.espaco_id),
      'ministerios',(select jsonb_agg(ci.nome order by ci.codigo) from public.componentes_institucionais ci where ci.componente_id=any(e.componentes)),
      'culto',case when e.culto_ocorrencia is null then null else jsonb_build_object('id',e.culto_ocorrencia,'dia',e.culto_dia,'titulo',e.culto_titulo) end,
      'justificativa',f.justificativa,
      'pode_justificar',((d+e.inicio_local::time) at time zone c.fuso_iana)>statement_timestamp()) x
    from genesis_private.ensaios e join public.campus c on c.campus_id=e.campus_id
    cross join lateral (select g d from genesis_private.ensaio_datas(e.inicio_local,e.frequencia,e.limite_dia) g
      where g>=(statement_timestamp() at time zone c.fuso_iana)::date and g<=(statement_timestamp() at time zone c.fuso_iana)::date+60 order by g limit 8) dd
    left join genesis_private.ensaio_frequencia f on f.ensaio_id=e.ensaio_id and f.data_ensaio=dd.d and f.pessoa_id=v_pessoa
    where e.estado='homologado' and exists(select 1 from genesis_private.ensaio_convocados(e.ensaio_id) p where p=v_pessoa)
    union all
    select jsonb_build_object('ensaio_id',e.ensaio_id,'dia',e.inicio_local::date,'titulo',e.titulo,'estado',e.estado,'campus_id',e.campus_id,'campus',c.nome,
      'inicio_local',e.inicio_local,'fim_local',e.fim_local,'observacoes',e.observacoes,'motivo',e.motivo_encerramento,
      'local',(select s.nome from genesis_private.igrejas_espacos s where s.espaco_id=e.espaco_id),
      'ministerios',(select jsonb_agg(ci.nome order by ci.codigo) from public.componentes_institucionais ci where ci.componente_id=any(e.componentes)),
      'culto',jsonb_build_object('id',e.culto_ocorrencia,'dia',e.culto_dia,'titulo',e.culto_titulo),'proposta',true,
      'pode_cancelar',e.estado='proposto')
    from genesis_private.ensaios e join public.campus c on c.campus_id=e.campus_id
    where e.proposto_por=v_ator and e.estado in ('proposto','recusado') and e.homologado_em is null and e.inicio_local::date>=(statement_timestamp() at time zone c.fuso_iana)::date
  ) s),'[]'::jsonb);
end $function$;

drop function genesis_private.ensaio_habilitado(text), genesis_private.apresentacao_habilitada(text);
alter table genesis_private.ensaios drop constraint ensaios_apresentacao_fk, drop constraint ensaios_local_unico,
  drop column apresentacao_id, drop column local_externo;
drop table genesis_private.ensaio_convocacoes, genesis_private.apresentacao_elenco, genesis_private.apresentacoes;
revoke all on function genesis_private.ensaio_convocados(uuid) from public, anon, authenticated;
revoke all on function public.ensaio_salvar(uuid,uuid,jsonb), public.ensaios_painel(uuid), public.meus_ensaios() from public, anon;
grant execute on function public.ensaio_salvar(uuid,uuid,jsonb), public.ensaios_painel(uuid), public.meus_ensaios() to authenticated;
delete from supabase_migrations.schema_migrations where version = '20261210000731';
-- Conferir e então: commit;
