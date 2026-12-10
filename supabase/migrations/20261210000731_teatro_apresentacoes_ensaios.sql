-- Teatro V01 (ARQ-TEATRO-INTERCESSAO-PACOTES-V01-20261209; DIR-ACEITE-VISUAL-TEATRO-INTERCESSAO-V01-20261209; SOL-ENG01-FILA-CONTINUA-20261209).
-- Apresentação pontual (sem escala recorrente), elenco por apresentação e ensaio opcionalmente ligado a ela.
-- Reaproveita: Agenda (atividade interna única), reservas com a mesma regra de conflito, motor de ensaios do Worship,
-- liderança vigente (escala_editor), vínculo ministerial e pendências de serviço (servico_pendencias), auditoria e idempotência.
-- Habilitação de ensaios: Worship Vocal, Worship Instrumental, Dança e Teatro. O ensaio conjunto continua só Vocal + Instrumental.
-- Dança e Teatro: convocação explícita (lista da liderança ou elenco da apresentação); local interno com reserva ou local externo informado.

alter table genesis_private.ensaios
  add column apresentacao_id uuid,
  add column local_externo text check (local_externo is null or char_length(btrim(local_externo)) between 3 and 200),
  add constraint ensaios_local_unico check (espaco_id is null or local_externo is null);

create table genesis_private.ensaio_convocacoes (
  ensaio_id uuid not null references genesis_private.ensaios(ensaio_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  primary key (ensaio_id,pessoa_id)
);

create table genesis_private.apresentacoes (
  apresentacao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  componente_id uuid not null references public.componentes_institucionais(componente_id),
  titulo text not null check (char_length(btrim(titulo)) between 3 and 120),
  observacoes text check (observacoes is null or char_length(observacoes)<=1000),
  ocorrencia_id uuid,
  ocorrencia_dia date,
  ocorrencia_titulo text,
  atividade_id uuid references genesis_private.agenda_atividades(atividade_id),
  inicio_local timestamp not null,
  fim_local timestamp,
  estado text not null default 'prevista' check (estado in ('prevista','cancelada')),
  versao integer not null default 1,
  criado_por uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  atualizado_por uuid references genesis_private.usuarios(usuario_id),
  atualizado_em timestamptz,
  cancelado_por uuid references genesis_private.usuarios(usuario_id),
  cancelado_em timestamptz,
  motivo_cancelamento text check (motivo_cancelamento is null or char_length(motivo_cancelamento) between 3 and 500),
  check ((ocorrencia_id is null)=(ocorrencia_dia is null)),
  check ((ocorrencia_id is null)<>(atividade_id is null)),
  check (fim_local is null or (fim_local>inicio_local and fim_local-inicio_local<=interval '12 hours')),
  check ((estado='cancelada')=(cancelado_em is not null))
);
create index apresentacoes_campus on genesis_private.apresentacoes(campus_id,componente_id,inicio_local);
create unique index apresentacoes_ocorrencia_unica on genesis_private.apresentacoes(componente_id,ocorrencia_id,ocorrencia_dia)
  where ocorrencia_id is not null and estado='prevista';

create table genesis_private.apresentacao_elenco (
  elenco_id uuid primary key default gen_random_uuid(),
  apresentacao_id uuid not null references genesis_private.apresentacoes(apresentacao_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  incluido_por uuid not null references genesis_private.usuarios(usuario_id),
  incluido_em timestamptz not null default statement_timestamp(),
  removido_por uuid references genesis_private.usuarios(usuario_id),
  removido_em timestamptz
);
create unique index apresentacao_elenco_ativo on genesis_private.apresentacao_elenco(apresentacao_id,pessoa_id) where removido_em is null;

alter table genesis_private.ensaios add constraint ensaios_apresentacao_fk foreign key (apresentacao_id) references genesis_private.apresentacoes(apresentacao_id);

alter table genesis_private.ensaio_convocacoes enable row level security;
alter table genesis_private.apresentacoes enable row level security;
alter table genesis_private.apresentacao_elenco enable row level security;
revoke all on genesis_private.ensaio_convocacoes, genesis_private.apresentacoes, genesis_private.apresentacao_elenco from public, anon, authenticated;

-- Ministérios com ensaio habilitado (A10; Teatro V01 §Fluxo). Fonte única para servidor e painel.
create or replace function genesis_private.ensaio_habilitado(codigo text)
 returns boolean language sql immutable set search_path to ''
as $function$ select codigo in ('worship_vocal','worship_instrumental','danca','teatro') $function$;

-- Ministérios com apresentação pontual habilitada (Teatro V01). Dança e demais seguem sem apresentação até nova decisão.
create or replace function genesis_private.apresentacao_habilitada(codigo text)
 returns boolean language sql immutable set search_path to ''
as $function$ select codigo in ('teatro') $function$;

-- Convocados: lista explícita (Dança/Teatro) quando existir; senão, a regra do Worship (designações do culto ou vínculos ativos).
create or replace function genesis_private.ensaio_convocados(alvo uuid)
 returns setof uuid language sql stable security definer set search_path to ''
as $function$
  select c.pessoa_id from genesis_private.ensaio_convocacoes c where c.ensaio_id=alvo
  union
  select distinct d.pessoa_id from genesis_private.ensaios e join genesis_private.escala_designacoes d
      on d.ocorrencia_id=e.culto_ocorrencia and d.campus_id=e.campus_id and d.componente_id=any(e.componentes)
    where e.ensaio_id=alvo and e.culto_ocorrencia is not null and d.publicada_em is not null and d.removida_em is null
      and d.resposta is distinct from 'recusada'
      and not exists(select 1 from genesis_private.ensaio_convocacoes c where c.ensaio_id=alvo)
  union
  select distinct v.pessoa_id from genesis_private.ensaios e join genesis_private.ministerio_vinculos v
      on v.campus_id=e.campus_id and v.componente_id=any(e.componentes)
    where e.ensaio_id=alvo and e.culto_ocorrencia is null and v.inicio_em<=statement_timestamp() and (v.fim_em is null or v.fim_em>statement_timestamp())
      and not exists(select 1 from genesis_private.ensaio_convocacoes c where c.ensaio_id=alvo)
$function$;

-- Cadastro do ensaio. Worship: regra anterior preservada (liderança cadastra homologado; Condutor propõe o do próprio culto).
-- Dança/Teatro: só a liderança vigente do ministério; um ministério por ensaio; sem culto; apresentação opcional do mesmo
-- ministério e campus; convocados = lista informada (ou o elenco da apresentação), todos com vínculo ativo no ministério.
create or replace function public.ensaio_salvar(op uuid, campus uuid, dados jsonb)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare v_comps uuid[]; v_codigos text[]; v_vocal uuid; v_lider boolean; v_cond boolean; v_id uuid; v_fuso text; v_ini timestamp; v_fim timestamp; v_freq text:=coalesce(dados->>'frequencia','unica');
  v_lim date:=nullif(dados->>'limite_dia','')::date; v_culto uuid:=nullif(dados->>'culto_ocorrencia','')::uuid; v_cdia date:=nullif(dados->>'culto_dia','')::date;
  v_espaco uuid:=nullif(dados->>'espaco_id','')::uuid; v_item jsonb; v_titulo text; cmd jsonb:=jsonb_build_array(campus,dados);
  v_worship boolean; v_apres genesis_private.apresentacoes%rowtype; v_externo text:=nullif(btrim(dados->>'local_externo'),''); v_conv uuid[];
begin
  select array_agg(c.componente_id order by c.codigo),array_agg(c.codigo order by c.codigo) into v_comps,v_codigos from public.componentes_institucionais c
    where c.ativo and c.codigo in (select jsonb_array_elements_text(coalesce(dados->'componentes','[]'::jsonb))) and genesis_private.ensaio_habilitado(c.codigo);
  select c.componente_id into strict v_vocal from public.componentes_institucionais c where c.codigo='worship_vocal';
  if v_comps is null or cardinality(v_comps)<>jsonb_array_length(coalesce(dados->'componentes','[]'::jsonb)) then
    raise exception 'Escolha o Worship Vocal, o Instrumental ou os dois' using errcode='22023';
  end if;
  v_worship:=v_codigos<@array['worship_vocal','worship_instrumental'];
  if not v_worship and cardinality(v_comps)<>1 then
    raise exception 'Ensaio conjunto só para Worship Vocal e Instrumental; Dança e Teatro ensaiam separados' using errcode='22023';
  end if;
  v_lider:=genesis_private.ensaio_lider(campus,v_comps);
  v_cond:=v_worship and not v_lider and v_culto is not null and v_vocal=any(v_comps) and genesis_private.repertorio_condutor(campus,v_culto);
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
    if not v_worship then raise exception 'Ensaio de Dança ou Teatro não se vincula a culto; vincule a apresentação' using errcode='22023'; end if;
    v_item:=genesis_private.agenda_resolver(campus,v_culto,v_cdia);
    if v_item is null or v_item->>'estado' in ('cancelada','realizada') then raise exception 'Culto indisponível' using errcode='22023'; end if;
    if (v_ini at time zone v_fuso)>=(v_item->>'inicio_utc')::timestamptz then raise exception 'O ensaio precisa acontecer antes do culto' using errcode='22023'; end if;
  end if;
  if v_espaco is not null and not exists(select 1 from genesis_private.igrejas_espacos s where s.espaco_id=v_espaco and s.campus_id=campus and s.ativo) then
    raise exception 'Espaço indisponível neste campus' using errcode='22023';
  end if;
  if v_worship then
    if v_externo is not null or nullif(dados->>'apresentacao_id','') is not null or jsonb_array_length(coalesce(dados->'convocados','[]'::jsonb))>0 then
      raise exception 'Local externo, apresentação e convocação nominal não se aplicam ao ensaio do Worship' using errcode='22023';
    end if;
  else
    if v_espaco is not null and v_externo is not null then raise exception 'Escolha um espaço interno ou informe o local externo' using errcode='22023'; end if;
    if v_externo is not null and char_length(v_externo) not between 3 and 200 then raise exception 'Informe o local externo com 3 a 200 caracteres' using errcode='22023'; end if;
    if nullif(dados->>'apresentacao_id','') is not null then
      select * into v_apres from genesis_private.apresentacoes a where a.apresentacao_id=(dados->>'apresentacao_id')::uuid;
      if v_apres.apresentacao_id is null or v_apres.campus_id<>campus or v_apres.componente_id<>v_comps[1] or v_apres.estado<>'prevista' then
        raise exception 'Apresentação indisponível para este ensaio' using errcode='22023';
      end if;
      if v_ini>=v_apres.inicio_local then raise exception 'O ensaio precisa acontecer antes da apresentação' using errcode='22023'; end if;
    end if;
    select array_agg(distinct x::uuid) into v_conv from jsonb_array_elements_text(coalesce(dados->'convocados','[]'::jsonb)) x;
    if v_conv is null and v_apres.apresentacao_id is not null then
      select array_agg(el.pessoa_id) into v_conv from genesis_private.apresentacao_elenco el where el.apresentacao_id=v_apres.apresentacao_id and el.removido_em is null;
    end if;
    if v_conv is null then raise exception 'Selecione os convocados do ensaio' using errcode='22023'; end if;
    if exists(select 1 from unnest(v_conv) p where not exists(select 1 from genesis_private.ministerio_vinculos v
        where v.pessoa_id=p and v.campus_id=campus and v.componente_id=v_comps[1] and v.fim_em is null)) then
      raise exception 'Convocação indevida: só integrantes com vínculo ativo neste ministério' using errcode='22023';
    end if;
  end if;
  v_titulo:=coalesce(nullif(btrim(dados->>'titulo'),''),case when cardinality(v_comps)=2 then 'Worship conjunto' when v_comps[1]=v_vocal then 'Worship Vocal'
    when v_codigos[1]='worship_instrumental' then 'Worship Instrumental' else coalesce(v_apres.titulo,(select c.nome from public.componentes_institucionais c where c.componente_id=v_comps[1])) end);
  insert into genesis_private.ensaios(campus_id,componentes,culto_ocorrencia,culto_dia,culto_titulo,titulo,observacoes,espaco_id,inicio_local,fim_local,frequencia,limite_dia,estado,proposto_por,
      apresentacao_id,local_externo)
    values(campus,v_comps,v_culto,v_cdia,v_item->>'titulo',left(v_titulo,120),nullif(btrim(dados->>'observacoes'),''),v_espaco,v_ini,v_fim,v_freq,v_lim,'proposto',genesis_private.ator(),
      v_apres.apresentacao_id,v_externo)
    returning ensaio_id into v_id;
  if v_conv is not null then insert into genesis_private.ensaio_convocacoes(ensaio_id,pessoa_id) select v_id,p from unnest(v_conv) p; end if;
  if v_lider then perform genesis_private.ensaio_materializar(v_id); end if;
  perform genesis_private.auditar('ensaio_salvar',op,cmd,'ensaio',v_id,campus,null);
  return v_id;
end $function$;

-- Painel de ensaios da liderança: mesmo contrato, com os ministérios habilitados e o local externo/apresentação.
create or replace function public.ensaios_painel(campus uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_hom boolean:=genesis_private.repertorio_homologador(campus); v_fuso text; v_hoje date; v_comps jsonb;
begin
  select coalesce(jsonb_agg(jsonb_build_object('codigo',c.codigo,'nome',c.nome) order by c.codigo),'[]'::jsonb) into v_comps
    from public.componentes_institucionais c where c.ativo and genesis_private.ensaio_habilitado(c.codigo) and genesis_private.escala_editor(campus,c.componente_id);
  if jsonb_array_length(v_comps)=0 and not v_hom then raise exception 'Ensaios indisponíveis' using errcode='42501'; end if;
  select c.fuso_iana into strict v_fuso from public.campus c where c.campus_id=campus;
  v_hoje:=(statement_timestamp() at time zone v_fuso)::date;
  return jsonb_build_object('pode_homologar',v_hom,'componentes',v_comps,
    'espacos',coalesce((select jsonb_agg(jsonb_build_object('id',s.espaco_id,'nome',s.nome,'compartilhavel',s.compartilhavel) order by s.nome)
      from genesis_private.igrejas_espacos s where s.campus_id=campus and s.ativo),'[]'::jsonb),
    'ensaios',coalesce((select jsonb_agg(jsonb_build_object('ensaio_id',e.ensaio_id,'titulo',e.titulo,'estado',e.estado,
        'ministerios',(select jsonb_agg(c.nome order by c.codigo) from public.componentes_institucionais c where c.componente_id=any(e.componentes)),
        'codigos',(select jsonb_agg(c.codigo order by c.codigo) from public.componentes_institucionais c where c.componente_id=any(e.componentes)),
        'culto',case when e.culto_ocorrencia is null then null else jsonb_build_object('id',e.culto_ocorrencia,'dia',e.culto_dia,'titulo',e.culto_titulo) end,
        'apresentacao',(select jsonb_build_object('id',a.apresentacao_id,'titulo',a.titulo) from genesis_private.apresentacoes a where a.apresentacao_id=e.apresentacao_id),
        'local',coalesce((select s.nome from genesis_private.igrejas_espacos s where s.espaco_id=e.espaco_id),e.local_externo),
        'local_externo',e.local_externo is not null,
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

-- Área pessoal: inclui o local externo e a apresentação; demais regras inalteradas.
create or replace function public.meus_ensaios()
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_pessoa uuid:=genesis_private.curso_pessoa(); v_ator uuid:=genesis_private.ator();
begin
  if v_pessoa is null then raise exception 'Sessão indisponível' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(x order by x->>'inicio_local') from (
    select jsonb_build_object('ensaio_id',e.ensaio_id,'dia',d,'titulo',e.titulo,'estado',e.estado,'campus_id',e.campus_id,'campus',c.nome,
      'inicio_local',d+e.inicio_local::time,'fim_local',d+e.fim_local::time,'observacoes',e.observacoes,
      'local',coalesce((select s.nome from genesis_private.igrejas_espacos s where s.espaco_id=e.espaco_id),e.local_externo),
      'ministerios',(select jsonb_agg(ci.nome order by ci.codigo) from public.componentes_institucionais ci where ci.componente_id=any(e.componentes)),
      'culto',case when e.culto_ocorrencia is null then null else jsonb_build_object('id',e.culto_ocorrencia,'dia',e.culto_dia,'titulo',e.culto_titulo) end,
      'apresentacao',(select a.titulo from genesis_private.apresentacoes a where a.apresentacao_id=e.apresentacao_id),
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

-- Apresentação: cadastro e edição pela liderança vigente do ministério habilitado no campus.
-- Vínculo a culto/evento existente (sem duplicar a Agenda) ou atividade própria (ocorrência única interna na Agenda).
-- Edição exige a versão lida (concorrência); vínculo não muda depois de criado (cancele e registre outra).
create or replace function public.apresentacao_salvar(op uuid, campus uuid, dados jsonb)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare v_comp uuid; v_id uuid:=nullif(dados->>'apresentacao_id','')::uuid; v_atual genesis_private.apresentacoes%rowtype; v_fuso text; v_ini timestamp; v_fim timestamp;
  v_oc uuid:=nullif(dados->>'ocorrencia_id','')::uuid; v_dia date:=nullif(dados->>'ocorrencia_dia','')::date; v_item jsonb; v_tipo uuid; v_ativ uuid;
  v_titulo text:=btrim(coalesce(dados->>'titulo','')); v_obs text:=nullif(btrim(dados->>'observacoes'),''); v_ret uuid; cmd jsonb:=jsonb_build_array(campus,dados);
begin
  select c.componente_id into v_comp from public.componentes_institucionais c
    where c.ativo and c.codigo=coalesce(dados->>'componente','teatro') and genesis_private.apresentacao_habilitada(c.codigo);
  if v_comp is null or campus is null or not coalesce(genesis_private.escala_editor(campus,v_comp),false) then
    raise exception 'Apresentação indisponível' using errcode='42501';
  end if;
  if v_id is not null then
    select * into v_atual from genesis_private.apresentacoes a where a.apresentacao_id=v_id;
    if v_atual.apresentacao_id is null or v_atual.campus_id<>campus or v_atual.componente_id<>v_comp then raise exception 'Apresentação indisponível' using errcode='42501'; end if;
  end if;
  if char_length(v_titulo) not between 3 and 120 then raise exception 'Informe o título com 3 a 120 caracteres' using errcode='22023'; end if;
  if v_obs is not null and char_length(v_obs)>1000 then raise exception 'Observações com no máximo 1000 caracteres' using errcode='22023'; end if;
  v_ret:=genesis_private.iniciar('apresentacao_salvar',op,cmd);
  if v_ret is not null then return v_ret; end if;
  select c.fuso_iana into strict v_fuso from public.campus c where c.campus_id=campus;
  if v_id is not null then
    select * into v_atual from genesis_private.apresentacoes a where a.apresentacao_id=v_id for update;
    if v_atual.versao<>coalesce((dados->>'versao')::int,-1) then
      raise exception 'A apresentação foi alterada por outra pessoa. Recarregue antes de salvar.' using errcode='40001';
    end if;
    if v_atual.estado<>'prevista' then raise exception 'Apresentação cancelada não é editada' using errcode='22023'; end if;
    if v_atual.atividade_id is not null then
      if coalesce(dados->>'inicio','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' or coalesce(dados->>'fim','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' then
        raise exception 'Informe a data e os horários da apresentação' using errcode='22023';
      end if;
      v_ini:=(dados->>'inicio')::timestamp; v_fim:=(dados->>'fim')::timestamp;
      if v_fim<=v_ini or v_fim-v_ini>interval '12 hours' or (v_ini at time zone v_fuso)<=statement_timestamp() then
        raise exception 'A apresentação precisa ser futura, com término depois do início e no máximo 12 horas' using errcode='22023';
      end if;
      update genesis_private.agenda_atividades a set titulo=left('Apresentação · '||v_titulo,140),descricao=coalesce(v_obs,''),inicio_local=v_ini,fim_local=v_fim
        where a.atividade_id=v_atual.atividade_id;
    else v_ini:=v_atual.inicio_local; v_fim:=v_atual.fim_local; end if;
    update genesis_private.apresentacoes a set titulo=v_titulo,observacoes=v_obs,inicio_local=v_ini,fim_local=v_fim,versao=a.versao+1,
      atualizado_por=genesis_private.ator(),atualizado_em=statement_timestamp() where a.apresentacao_id=v_id;
    perform genesis_private.auditar('apresentacao_salvar',op,cmd,'apresentacao',v_id,campus,null);
    return v_id;
  end if;
  if v_oc is not null then
    v_item:=genesis_private.agenda_resolver(campus,v_oc,v_dia);
    if v_item is null or v_item->>'estado' in ('cancelada','realizada') then raise exception 'Atividade da Agenda indisponível' using errcode='22023'; end if;
    if (v_item->>'inicio_utc')::timestamptz<=statement_timestamp() then raise exception 'A atividade vinculada precisa ser futura' using errcode='22023'; end if;
    if exists(select 1 from genesis_private.apresentacoes a where a.componente_id=v_comp and a.ocorrencia_id=v_oc and a.ocorrencia_dia=v_dia and a.estado='prevista') then
      raise exception 'Já existe apresentação deste ministério nesta atividade' using errcode='22023';
    end if;
    insert into genesis_private.apresentacoes(campus_id,componente_id,titulo,observacoes,ocorrencia_id,ocorrencia_dia,ocorrencia_titulo,inicio_local,fim_local,criado_por)
      values(campus,v_comp,v_titulo,v_obs,v_oc,v_dia,v_item->>'titulo',(v_item->>'inicio_local')::timestamp,nullif(v_item->>'fim_local','')::timestamp,genesis_private.ator())
      returning apresentacao_id into v_id;
  else
    if coalesce(dados->>'inicio','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' or coalesce(dados->>'fim','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' then
      raise exception 'Informe a data e os horários da apresentação' using errcode='22023';
    end if;
    v_ini:=(dados->>'inicio')::timestamp; v_fim:=(dados->>'fim')::timestamp;
    if v_fim<=v_ini or v_fim-v_ini>interval '12 hours' or (v_ini at time zone v_fuso)<=statement_timestamp() then
      raise exception 'A apresentação precisa ser futura, com término depois do início e no máximo 12 horas' using errcode='22023';
    end if;
    insert into genesis_private.agenda_tipos(campus_id,referencia,nome) values(campus,'apresentacao','Apresentação ministerial')
      on conflict (campus_id,referencia) do nothing;
    select t.tipo_id into strict v_tipo from genesis_private.agenda_tipos t where t.campus_id=campus and t.referencia='apresentacao';
    insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,limite_dia,
        limite_quantidade,estado,visibilidade,autor)
      values(campus,v_tipo,left('Apresentação · '||v_titulo,140),coalesce(v_obs,''),'presencial',v_ini,v_fim,v_fuso,'unica',1,null,null,'confirmada','liderancas',genesis_private.ator())
      returning atividade_id into v_ativ;
    insert into genesis_private.apresentacoes(campus_id,componente_id,titulo,observacoes,atividade_id,inicio_local,fim_local,criado_por)
      values(campus,v_comp,v_titulo,v_obs,v_ativ,v_ini,v_fim,genesis_private.ator()) returning apresentacao_id into v_id;
  end if;
  perform genesis_private.auditar('apresentacao_salvar',op,cmd,'apresentacao',v_id,campus,null);
  return v_id;
end $function$;

-- Cancelamento: atividade própria cancelada na Agenda; vínculo com culto/evento não altera a atividade da igreja.
-- Elenco e ensaios ficam no histórico; ensaios ligados seguem o cancelamento do próprio ensaio (motor vigente).
create or replace function public.apresentacao_cancelar(op uuid, apresentacao uuid, motivo text)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare a genesis_private.apresentacoes%rowtype; v_ret uuid; cmd jsonb:=jsonb_build_array(apresentacao,nullif(btrim(motivo),''));
begin
  select * into a from genesis_private.apresentacoes x where x.apresentacao_id=apresentacao;
  if a.apresentacao_id is null or not coalesce(genesis_private.escala_editor(a.campus_id,a.componente_id),false) then
    raise exception 'Apresentação indisponível' using errcode='42501';
  end if;
  if char_length(coalesce(btrim(motivo),''))<3 then raise exception 'Informe o motivo do cancelamento' using errcode='22023'; end if;
  v_ret:=genesis_private.iniciar('apresentacao_cancelar',op,cmd);
  if v_ret is not null then return v_ret; end if;
  select * into a from genesis_private.apresentacoes x where x.apresentacao_id=apresentacao for update;
  if a.estado<>'prevista' then raise exception 'Apresentação já cancelada' using errcode='22023'; end if;
  if a.atividade_id is not null then update genesis_private.agenda_atividades x set estado='cancelada' where x.atividade_id=a.atividade_id; end if;
  update genesis_private.apresentacoes x set estado='cancelada',cancelado_por=genesis_private.ator(),cancelado_em=statement_timestamp(),motivo_cancelamento=btrim(motivo),
    versao=x.versao+1 where x.apresentacao_id=apresentacao;
  perform genesis_private.auditar('apresentacao_cancelar',op,cmd,'apresentacao',apresentacao,a.campus_id,null);
  return apresentacao;
end $function$;

-- Elenco: lista completa desejada. Cada pessoa precisa de vínculo ativo e sem pendências de serviço (servico_pendencias:
-- batismo, termo, Trilha, Gabinete, nascimento, idade mínima e autorização do responsável para menor). Ficha única (pessoa_id).
-- Retirada preserva o histórico. Concorrência pela versão da apresentação.
create or replace function public.apresentacao_elenco_definir(op uuid, apresentacao uuid, pessoas uuid[], versao integer)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare a genesis_private.apresentacoes%rowtype; v_ret uuid; v_p uuid; v_pend text[]; v_nome text; v_lista uuid[];
  cmd jsonb;
begin
  select array_agg(distinct p order by p) into v_lista from unnest(coalesce(pessoas,'{}')) p where p is not null;
  cmd:=jsonb_build_array(apresentacao,v_lista,versao);
  select * into a from genesis_private.apresentacoes x where x.apresentacao_id=apresentacao;
  if a.apresentacao_id is null or not coalesce(genesis_private.escala_editor(a.campus_id,a.componente_id),false) then
    raise exception 'Apresentação indisponível' using errcode='42501';
  end if;
  v_ret:=genesis_private.iniciar('apresentacao_elenco_definir',op,cmd);
  if v_ret is not null then return v_ret; end if;
  select * into a from genesis_private.apresentacoes x where x.apresentacao_id=apresentacao for update;
  if a.versao<>coalesce(versao,-1) then raise exception 'A apresentação foi alterada por outra pessoa. Recarregue antes de salvar.' using errcode='40001'; end if;
  if a.estado<>'prevista' then raise exception 'Apresentação cancelada não muda o elenco' using errcode='22023'; end if;
  foreach v_p in array coalesce(v_lista,'{}') loop
    if exists(select 1 from genesis_private.apresentacao_elenco e where e.apresentacao_id=apresentacao and e.pessoa_id=v_p and e.removido_em is null) then continue; end if;
    v_pend:=genesis_private.servico_pendencias(a.campus_id,v_p,a.componente_id,null);
    if cardinality(v_pend)>0 then
      select p.nome into v_nome from public.pessoas p where p.pessoa_id=v_p;
      raise exception '% não está elegível para o elenco. Pendente: %',coalesce(v_nome,'Pessoa'),array_to_string(v_pend,', ') using errcode='22023';
    end if;
    insert into genesis_private.apresentacao_elenco(apresentacao_id,pessoa_id,incluido_por) values(apresentacao,v_p,genesis_private.ator());
  end loop;
  update genesis_private.apresentacao_elenco e set removido_por=genesis_private.ator(),removido_em=statement_timestamp()
    where e.apresentacao_id=apresentacao and e.removido_em is null and not (e.pessoa_id=any(coalesce(v_lista,'{}')));
  update genesis_private.apresentacoes x set versao=x.versao+1,atualizado_por=genesis_private.ator(),atualizado_em=statement_timestamp() where x.apresentacao_id=apresentacao;
  perform genesis_private.auditar('apresentacao_elenco_definir',op,cmd,'apresentacao',apresentacao,a.campus_id,null);
  return apresentacao;
end $function$;

-- Painel do Teatro (liderança vigente do campus): liderança, integrantes com pendências, apresentações, elenco,
-- atividades futuras da Agenda para vínculo, espaços e histórico (auditoria das apresentações e ensaios do ministério).
create or replace function public.teatro_painel(campus uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_comp uuid; v_fuso text; v_hoje date;
begin
  select c.componente_id into v_comp from public.componentes_institucionais c where c.codigo='teatro' and c.ativo;
  if v_comp is null or campus is null or not coalesce(genesis_private.escala_editor(campus,v_comp),false) then
    raise exception 'Teatro indisponível' using errcode='42501';
  end if;
  select c.fuso_iana into strict v_fuso from public.campus c where c.campus_id=campus;
  v_hoje:=(statement_timestamp() at time zone v_fuso)::date;
  return jsonb_build_object('componente_id',v_comp,
    'lideranca',coalesce((select jsonb_agg(jsonb_build_object('nome',p.nome,'classe',l.classe) order by l.classe,p.nome)
      from genesis_private.ministerio_liderancas l join public.pessoas p on p.pessoa_id=l.pessoa_id
      where l.campus_id=campus and l.componente_id=v_comp and l.fim_em is null),'[]'::jsonb),
    'integrantes',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',p.nome,
        'pendencias',to_jsonb(genesis_private.servico_pendencias(campus,p.pessoa_id,v_comp,null))) order by p.nome)
      from genesis_private.ministerio_vinculos v join public.pessoas p on p.pessoa_id=v.pessoa_id
      where v.campus_id=campus and v.componente_id=v_comp and v.fim_em is null),'[]'::jsonb),
    'apresentacoes',coalesce((select jsonb_agg(jsonb_build_object('apresentacao_id',a.apresentacao_id,'titulo',a.titulo,'observacoes',a.observacoes,
        'estado',a.estado,'versao',a.versao,'inicio_local',a.inicio_local,'fim_local',a.fim_local,
        'vinculo',case when a.ocorrencia_id is not null then jsonb_build_object('ocorrencia_id',a.ocorrencia_id,'dia',a.ocorrencia_dia,'titulo',a.ocorrencia_titulo) end,
        'propria',a.atividade_id is not null,'motivo',a.motivo_cancelamento,
        'elenco',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',p.nome) order by p.nome)
          from genesis_private.apresentacao_elenco e join public.pessoas p on p.pessoa_id=e.pessoa_id
          where e.apresentacao_id=a.apresentacao_id and e.removido_em is null),'[]'::jsonb)) order by a.inicio_local)
      from genesis_private.apresentacoes a where a.campus_id=campus and a.componente_id=v_comp and a.inicio_local::date>=v_hoje-30),'[]'::jsonb),
    'historico',coalesce((select jsonb_agg(h order by h->>'quando' desc) from (
      select jsonb_build_object('quando',ev.ocorrido_em,'acao',ev.acao,'registro',coalesce(a.titulo,en.titulo),
          'ator',(select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id=ev.ator_usuario_id)) h
        from genesis_private.eventos_auditoria ev
        left join genesis_private.apresentacoes a on ev.entidade='apresentacao' and a.apresentacao_id=ev.registro_id
        left join genesis_private.ensaios en on ev.entidade='ensaio' and en.ensaio_id=ev.registro_id
        where ev.campus_id=campus and ((a.componente_id=v_comp) or (v_comp=any(en.componentes)))
        order by ev.ocorrido_em desc limit 50) z),'[]'::jsonb));
end $function$;

-- Área pessoal: apresentações previstas em que a pessoa está no elenco (qualquer modo).
create or replace function public.minhas_apresentacoes()
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_pessoa uuid:=genesis_private.curso_pessoa();
begin
  if v_pessoa is null then raise exception 'Sessão indisponível' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('apresentacao_id',a.apresentacao_id,'titulo',a.titulo,'campus',c.nome,'ministerio',ci.nome,
      'inicio_local',a.inicio_local,'fim_local',a.fim_local,'vinculo',a.ocorrencia_titulo,'observacoes',a.observacoes) order by a.inicio_local)
    from genesis_private.apresentacao_elenco e join genesis_private.apresentacoes a on a.apresentacao_id=e.apresentacao_id
    join public.campus c on c.campus_id=a.campus_id join public.componentes_institucionais ci on ci.componente_id=a.componente_id
    where e.pessoa_id=v_pessoa and e.removido_em is null and a.estado='prevista'
      and a.inicio_local>=(statement_timestamp() at time zone c.fuso_iana)::date),'[]'::jsonb);
end $function$;

revoke all on function genesis_private.ensaio_habilitado(text), genesis_private.apresentacao_habilitada(text) from public, anon, authenticated;
revoke all on function public.apresentacao_salvar(uuid,uuid,jsonb), public.apresentacao_cancelar(uuid,uuid,text),
  public.apresentacao_elenco_definir(uuid,uuid,uuid[],integer), public.teatro_painel(uuid), public.minhas_apresentacoes() from public, anon;
grant execute on function public.apresentacao_salvar(uuid,uuid,jsonb), public.apresentacao_cancelar(uuid,uuid,text),
  public.apresentacao_elenco_definir(uuid,uuid,uuid[],integer), public.teatro_painel(uuid), public.minhas_apresentacoes() to authenticated;
