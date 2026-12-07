-- Worship B5b · ensaios (A10 §§14–15 e 17; Complemento Worship integrado v1.0, deliberação 8; W16–W17).
-- O ensaio homologado vira uma atividade interna da Agenda (visibilidade "liderancas", fora da agenda pública) e, se houver local,
-- uma reserva por ocorrência em agenda_reservas, com a mesma verificação de conflito das reservas diretas. Sem agenda paralela.
-- Ensaio conjunto: um só evento e uma só reserva para Vocal e Instrumental. Convocação calculada e deduplicada por pessoa.
-- Ausência e justificativa não alteram a escala do culto.

create table genesis_private.ensaios (
  ensaio_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  componentes uuid[] not null check (cardinality(componentes) between 1 and 2),
  culto_ocorrencia uuid,
  culto_dia date,
  culto_titulo text,
  titulo text not null check (char_length(btrim(titulo)) between 1 and 120),
  observacoes text check (observacoes is null or char_length(observacoes)<=1000),
  espaco_id uuid,
  inicio_local timestamp not null,
  fim_local timestamp not null,
  frequencia text not null check (frequencia in ('unica','semanal')),
  limite_dia date,
  estado text not null check (estado in ('proposto','homologado','recusado','cancelado')),
  atividade_id uuid references genesis_private.agenda_atividades(atividade_id),
  proposto_por uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  homologado_por uuid references genesis_private.usuarios(usuario_id),
  homologado_em timestamptz,
  encerrado_por uuid references genesis_private.usuarios(usuario_id),
  encerrado_em timestamptz,
  motivo_encerramento text check (motivo_encerramento is null or char_length(motivo_encerramento) between 3 and 500),
  foreign key (campus_id,espaco_id) references genesis_private.igrejas_espacos(campus_id,espaco_id),
  check (fim_local>inicio_local and fim_local-inicio_local<=interval '12 hours'),
  check ((frequencia='unica' and limite_dia is null) or (frequencia='semanal' and limite_dia is not null and culto_ocorrencia is null)),
  check ((culto_ocorrencia is null)=(culto_dia is null)),
  check ((estado='homologado')=(homologado_em is not null and atividade_id is not null) or estado='cancelado')
);
create index ensaios_campus on genesis_private.ensaios(campus_id,inicio_local);

create table genesis_private.ensaio_frequencia (
  ensaio_id uuid not null references genesis_private.ensaios(ensaio_id),
  data_ensaio date not null,
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  justificativa text check (justificativa is null or char_length(btrim(justificativa)) between 3 and 500),
  justificada_em timestamptz,
  presenca text check (presenca in ('presente','ausente')),
  presenca_por uuid references genesis_private.usuarios(usuario_id),
  presenca_em timestamptz,
  primary key (ensaio_id,data_ensaio,pessoa_id)
);
alter table genesis_private.ensaios enable row level security;
alter table genesis_private.ensaio_frequencia enable row level security;
revoke all on genesis_private.ensaios, genesis_private.ensaio_frequencia from public, anon, authenticated;

-- Datas do ensaio: única ou semanal até a data limite.
create or replace function genesis_private.ensaio_datas(inicio timestamp, freq text, limite date)
 returns setof date language sql immutable set search_path to ''
as $function$
  select g::date from generate_series(inicio::date::timestamp,(case when freq='semanal' then limite else inicio::date end)::timestamp,interval '7 days') g
$function$;

-- Convocados: com culto, as designações publicadas e não recusadas dos ministérios do ensaio nesse culto;
-- sem culto, os vínculos ativos desses ministérios. Uma pessoa dos dois ministérios aparece uma vez.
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

-- Liderança de algum ministério do ensaio (Modo Gestão).
create or replace function genesis_private.ensaio_lider(campus uuid, componentes uuid[])
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select exists(select 1 from unnest(componentes) c where genesis_private.escala_editor(campus,c))
$function$;

-- Homologação: atividade interna na Agenda e, com local, reserva por data, com a mesma regra de conflito de agenda_reservar.
create or replace function genesis_private.ensaio_materializar(alvo uuid)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare e genesis_private.ensaios%rowtype; v_fuso text; v_tipo uuid; v_ativ uuid; v_dia date; v_ini timestamptz; v_fim timestamptz;
  v_periodo tstzrange; v_conflitos uuid[]; v_comp boolean;
begin
  select * into strict e from genesis_private.ensaios x where x.ensaio_id=alvo for update;
  select c.fuso_iana into strict v_fuso from public.campus c where c.campus_id=e.campus_id;
  insert into genesis_private.agenda_tipos(campus_id,referencia,nome) values(e.campus_id,'ensaio','Ensaio ministerial')
    on conflict (campus_id,referencia) do nothing;
  select t.tipo_id into strict v_tipo from genesis_private.agenda_tipos t where t.campus_id=e.campus_id and t.referencia='ensaio';
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,limite_dia,
      limite_quantidade,estado,visibilidade,autor)
    values(e.campus_id,v_tipo,left('Ensaio · '||e.titulo,140),coalesce(e.observacoes,''),'presencial',e.inicio_local,e.fim_local,v_fuso,e.frequencia,1,e.limite_dia,
      null,'confirmada','liderancas',genesis_private.ator()) returning atividade_id into v_ativ;
  if e.espaco_id is not null then
    perform pg_advisory_xact_lock(hashtextextended('agenda-espacos:'||e.campus_id,0));
    update genesis_private.igrejas_espacos s set guarda=s.guarda+1 where s.espaco_id=e.espaco_id and s.campus_id=e.campus_id and s.ativo
      returning s.compartilhavel into v_comp;
    if not found then raise exception 'Espaço indisponível neste campus' using errcode='22023'; end if;
    for v_dia in select genesis_private.ensaio_datas(e.inicio_local,e.frequencia,e.limite_dia) loop
      v_ini:=(v_dia+e.inicio_local::time) at time zone v_fuso; v_fim:=v_ini+(e.fim_local-e.inicio_local);
      v_periodo:=tstzrange(v_ini,v_fim,'[)');
      select coalesce(array_agg(r.reserva_id),'{}') into v_conflitos from genesis_private.agenda_reservas r
        where r.espaco_id=e.espaco_id and r.liberado_em is null and r.periodo && v_periodo;
      if not v_comp and cardinality(v_conflitos)>0 then
        raise exception 'O espaço já está ocupado em %', to_char(v_dia,'DD/MM/YYYY') using errcode='23P01';
      end if;
      insert into genesis_private.agenda_reservas(campus_id,espaco_id,ocorrencia_id,fonte,origem_id,montagem,desmontagem,periodo,conflitos,criado_por)
        values(e.campus_id,e.espaco_id,md5('agenda:'||v_ativ||':'||v_dia)::uuid,'agenda',v_ativ,0,0,v_periodo,v_conflitos,genesis_private.ator());
    end loop;
  end if;
  update genesis_private.ensaios x set estado='homologado',atividade_id=v_ativ,homologado_por=genesis_private.ator(),homologado_em=statement_timestamp()
    where x.ensaio_id=alvo;
  return v_ativ;
end $function$;

-- Cadastro: liderança de um dos ministérios cadastra já homologado; o Condutor escalado propõe o ensaio do próprio culto,
-- sujeito à homologação pela liderança do Vocal. Ministérios por código; ensaio conjunto quando os dois são informados.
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

-- Homologação ou recusa da proposta do Condutor pela liderança do Worship Vocal.
create or replace function public.ensaio_homologar(op uuid, ensaio uuid, aprovar boolean, motivo text default null)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare e genesis_private.ensaios%rowtype; v_id uuid; cmd jsonb:=jsonb_build_array(ensaio,aprovar,nullif(btrim(motivo),''));
begin
  select * into e from genesis_private.ensaios x where x.ensaio_id=ensaio;
  if e.ensaio_id is null or not genesis_private.repertorio_homologador(e.campus_id) then
    raise exception 'Somente a liderança do Worship Vocal homologa o ensaio' using errcode='42501';
  end if;
  v_id:=genesis_private.iniciar('ensaio_homologar',op,cmd);
  if v_id is not null then return v_id; end if;
  select * into e from genesis_private.ensaios x where x.ensaio_id=ensaio for update;
  if e.estado<>'proposto' then raise exception 'Este ensaio não aguarda homologação' using errcode='22023'; end if;
  if aprovar then
    if (e.inicio_local at time zone (select c.fuso_iana from public.campus c where c.campus_id=e.campus_id))<=statement_timestamp() then
      raise exception 'O horário proposto já passou' using errcode='22023';
    end if;
    perform genesis_private.ensaio_materializar(ensaio);
  else
    if char_length(coalesce(btrim(motivo),''))<3 then raise exception 'Informe o motivo da recusa' using errcode='22023'; end if;
    update genesis_private.ensaios x set estado='recusado',encerrado_por=genesis_private.ator(),encerrado_em=statement_timestamp(),motivo_encerramento=btrim(motivo)
      where x.ensaio_id=ensaio;
  end if;
  perform genesis_private.auditar('ensaio_homologar',op,cmd,'ensaio',ensaio,e.campus_id,null);
  return ensaio;
end $function$;

-- Cancelamento: liderança de um dos ministérios do ensaio, ou quem propôs enquanto aguarda homologação.
-- Cancela a atividade interna da Agenda e libera as reservas; frequência e justificativas ficam no histórico.
create or replace function public.ensaio_cancelar(op uuid, ensaio uuid, motivo text)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare e genesis_private.ensaios%rowtype; v_id uuid; cmd jsonb:=jsonb_build_array(ensaio,nullif(btrim(motivo),''));
begin
  select * into e from genesis_private.ensaios x where x.ensaio_id=ensaio;
  if e.ensaio_id is null or not (genesis_private.ensaio_lider(e.campus_id,e.componentes) or (e.estado='proposto' and e.proposto_por=genesis_private.ator())) then
    raise exception 'Ensaio indisponível' using errcode='42501';
  end if;
  if char_length(coalesce(btrim(motivo),''))<3 then raise exception 'Informe o motivo do cancelamento' using errcode='22023'; end if;
  v_id:=genesis_private.iniciar('ensaio_cancelar',op,cmd);
  if v_id is not null then return v_id; end if;
  select * into e from genesis_private.ensaios x where x.ensaio_id=ensaio for update;
  if e.estado not in ('proposto','homologado') then raise exception 'Este ensaio já está encerrado' using errcode='22023'; end if;
  if e.atividade_id is not null then
    update genesis_private.agenda_atividades a set estado='cancelada' where a.atividade_id=e.atividade_id;
    update genesis_private.agenda_reservas r set liberado_em=statement_timestamp() where r.origem_id=e.atividade_id and r.fonte='agenda' and r.liberado_em is null;
  end if;
  update genesis_private.ensaios x set estado='cancelado',encerrado_por=genesis_private.ator(),encerrado_em=statement_timestamp(),motivo_encerramento=btrim(motivo)
    where x.ensaio_id=ensaio;
  perform genesis_private.auditar('ensaio_cancelar',op,cmd,'ensaio',ensaio,e.campus_id,null);
  return ensaio;
end $function$;

-- Justificativa antecipada de ausência pela pessoa convocada (qualquer modo). Texto vazio retira a justificativa.
create or replace function public.ensaio_justificar(op uuid, ensaio uuid, dia date, texto text)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare e genesis_private.ensaios%rowtype; v_pessoa uuid:=genesis_private.curso_pessoa(); v_id uuid; v_fuso text;
  cmd jsonb:=jsonb_build_array(ensaio,dia,nullif(btrim(texto),''));
begin
  select * into e from genesis_private.ensaios x where x.ensaio_id=ensaio;
  if v_pessoa is null or e.ensaio_id is null or e.estado<>'homologado' or not exists(select 1 from genesis_private.ensaio_convocados(ensaio) p where p=v_pessoa) then
    raise exception 'Ensaio indisponível' using errcode='42501';
  end if;
  select c.fuso_iana into strict v_fuso from public.campus c where c.campus_id=e.campus_id;
  if dia is null or not exists(select 1 from genesis_private.ensaio_datas(e.inicio_local,e.frequencia,e.limite_dia) d where d=dia)
    or ((dia+e.inicio_local::time) at time zone v_fuso)<=statement_timestamp() then
    raise exception 'A justificativa é registrada antes do ensaio' using errcode='22023';
  end if;
  if nullif(btrim(texto),'') is not null and char_length(btrim(texto)) not between 3 and 500 then
    raise exception 'Escreva a justificativa com 3 a 500 caracteres' using errcode='22023';
  end if;
  v_id:=genesis_private.iniciar('ensaio_justificar',op,cmd);
  if v_id is not null then return v_id; end if;
  insert into genesis_private.ensaio_frequencia(ensaio_id,data_ensaio,pessoa_id,justificativa,justificada_em)
    values(ensaio,dia,v_pessoa,nullif(btrim(texto),''),statement_timestamp())
    on conflict (ensaio_id,data_ensaio,pessoa_id) do update set justificativa=excluded.justificativa,justificada_em=excluded.justificada_em;
  perform genesis_private.auditar('ensaio_justificar',op,cmd,'ensaio',ensaio,e.campus_id,null);
  return ensaio;
end $function$;

-- Presença ou ausência registrada pela liderança a partir do dia do ensaio. Não altera a escala do culto.
create or replace function public.ensaio_presenca(op uuid, ensaio uuid, dia date, pessoa uuid, situacao text)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare e genesis_private.ensaios%rowtype; v_id uuid; cmd jsonb:=jsonb_build_array(ensaio,dia,pessoa,situacao);
begin
  select * into e from genesis_private.ensaios x where x.ensaio_id=ensaio;
  if e.ensaio_id is null or not genesis_private.ensaio_lider(e.campus_id,e.componentes) then raise exception 'Ensaio indisponível' using errcode='42501'; end if;
  if e.estado<>'homologado' or situacao is not null and situacao not in ('presente','ausente')
    or not exists(select 1 from genesis_private.ensaio_datas(e.inicio_local,e.frequencia,e.limite_dia) d where d=dia)
    or dia>(statement_timestamp() at time zone (select c.fuso_iana from public.campus c where c.campus_id=e.campus_id))::date
    or not exists(select 1 from genesis_private.ensaio_convocados(ensaio) p where p=pessoa) then
    raise exception 'Registre a presença de um convocado a partir do dia do ensaio' using errcode='22023';
  end if;
  v_id:=genesis_private.iniciar('ensaio_presenca',op,cmd);
  if v_id is not null then return v_id; end if;
  insert into genesis_private.ensaio_frequencia(ensaio_id,data_ensaio,pessoa_id,presenca,presenca_por,presenca_em)
    values(ensaio,dia,pessoa,situacao,genesis_private.ator(),statement_timestamp())
    on conflict (ensaio_id,data_ensaio,pessoa_id) do update set presenca=excluded.presenca,presenca_por=excluded.presenca_por,presenca_em=excluded.presenca_em;
  perform genesis_private.auditar('ensaio_presenca',op,cmd,'ensaio',ensaio,e.campus_id,null);
  return ensaio;
end $function$;

-- Painel da liderança: ensaios dos seus ministérios (e propostas que aguardam homologação Vocal), espaços e frequência por data.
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

-- Área pessoal: ensaios homologados em que a pessoa está convocada (próximas datas), com o culto para abrir o repertório,
-- e as propostas do próprio Condutor. Qualquer modo.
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

revoke all on function genesis_private.ensaio_datas(timestamp,text,date), genesis_private.ensaio_convocados(uuid), genesis_private.ensaio_lider(uuid,uuid[]),
  genesis_private.ensaio_materializar(uuid) from public, anon, authenticated;
revoke all on function public.ensaio_salvar(uuid,uuid,jsonb), public.ensaio_homologar(uuid,uuid,boolean,text), public.ensaio_cancelar(uuid,uuid,text),
  public.ensaio_justificar(uuid,uuid,date,text), public.ensaio_presenca(uuid,uuid,date,uuid,text), public.ensaios_painel(uuid), public.meus_ensaios() from public, anon;
grant execute on function public.ensaio_salvar(uuid,uuid,jsonb), public.ensaio_homologar(uuid,uuid,boolean,text), public.ensaio_cancelar(uuid,uuid,text),
  public.ensaio_justificar(uuid,uuid,date,text), public.ensaio_presenca(uuid,uuid,date,uuid,text), public.ensaios_painel(uuid), public.meus_ensaios() to authenticated;
