create table genesis_private.igrejas_espacos (
  espaco_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  nome text not null check (char_length(btrim(nome)) between 1 and 120),
  compartilhavel boolean not null default false,
  ativo boolean not null default true,
  guarda bigint not null default 0,
  unique(campus_id,espaco_id)
);
create unique index igrejas_espacos_nome on genesis_private.igrejas_espacos(campus_id,lower(nome));

create table genesis_private.agenda_reservas (
  reserva_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null,
  espaco_id uuid not null,
  ocorrencia_id uuid not null,
  fonte text not null check (fonte in ('agenda','igrejas')),
  origem_id uuid not null,
  montagem integer not null check (montagem between 0 and 1440),
  desmontagem integer not null check (desmontagem between 0 and 1440),
  periodo tstzrange not null check (not isempty(periodo)),
  usa_excecao boolean not null default false,
  justificativa text check (justificativa is null or char_length(btrim(justificativa)) between 1 and 500),
  autoridade uuid references genesis_private.usuarios(usuario_id),
  conflitos uuid[] not null default '{}',
  criado_por uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  liberado_em timestamptz,
  foreign key(campus_id,espaco_id) references genesis_private.igrejas_espacos(campus_id,espaco_id),
  check (not usa_excecao or (justificativa is not null and autoridade is not null))
);
create unique index agenda_reservas_ocorrencia_espaco on genesis_private.agenda_reservas(ocorrencia_id,espaco_id) where liberado_em is null;
create index agenda_reservas_periodo on genesis_private.agenda_reservas using gist(periodo) where liberado_em is null;

alter table genesis_private.igrejas_espacos enable row level security;
alter table genesis_private.agenda_reservas enable row level security;
revoke all on table genesis_private.igrejas_espacos,genesis_private.agenda_reservas from public,anon,authenticated,service_role;

create function public.igrejas_salvar_espaco(op uuid,campus_alvo uuid,alvo uuid,nome text,compartilhavel boolean,ativo boolean)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare registro uuid; nome_limpo text:=btrim(nome); cmd jsonb:=jsonb_build_array(campus_alvo,alvo,nome_limpo,compartilhavel,ativo);
begin
  if not genesis_private.pode_gerir_agenda(campus_alvo) then
    raise exception 'Gestão de espaços indisponível para este campus' using errcode='42501';
  end if;
  if nome_limpo is null or char_length(nome_limpo) not between 1 and 120 or compartilhavel is null or ativo is null then
    raise exception 'Informe os dados do espaço' using errcode='22023';
  end if;
  registro:=genesis_private.iniciar('igrejas_salvar_espaco',op,cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(hashtextextended('agenda-espacos:'||campus_alvo,0));
  if alvo is null then
    insert into genesis_private.igrejas_espacos(campus_id,nome,compartilhavel,ativo)
      values(campus_alvo,nome_limpo,compartilhavel,ativo) returning espaco_id into registro;
  else
    if not ativo and exists(select 1 from genesis_private.agenda_reservas r where r.espaco_id=alvo
      and r.campus_id=campus_alvo and r.liberado_em is null and upper(r.periodo)>statement_timestamp()) then
      raise exception 'Libere as reservas futuras antes de inativar este espaço' using errcode='22023';
    end if;
    update genesis_private.igrejas_espacos e set nome=nome_limpo,
      compartilhavel=igrejas_salvar_espaco.compartilhavel,ativo=igrejas_salvar_espaco.ativo
    where e.espaco_id=alvo and e.campus_id=campus_alvo returning e.espaco_id into registro;
    if not found then raise exception 'Espaço indisponível' using errcode='22023'; end if;
  end if;
  perform genesis_private.auditar('igrejas_salvar_espaco',op,cmd,'igreja_espaco',registro,campus_alvo,null);
  return registro;
end;
$$;

create function public.agenda_espacos(campus_alvo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare fuso text; gerir boolean;
begin
  if not genesis_private.pode_consultar_mapa(campus_alvo) then
    raise exception 'Espaços indisponíveis para este campus' using errcode='42501';
  end if;
  if de is null or ate is null or ate<de or ate-de>70 then
    raise exception 'Período inválido para consulta de espaços' using errcode='22023';
  end if;
  select c.fuso_iana into strict fuso from public.campus c where c.campus_id=campus_alvo;
  gerir:=genesis_private.pode_gerir_agenda(campus_alvo);
  return jsonb_build_object('gerir',gerir,'excepcao',genesis_private.permite('gestao',campus_alvo),
    'espacos',coalesce((select jsonb_agg(jsonb_build_object('id',e.espaco_id,'nome',e.nome,'ativo',e.ativo,
      'compartilhavel',e.compartilhavel) order by e.nome)
      from genesis_private.igrejas_espacos e where e.campus_id=campus_alvo and (gerir or e.ativo)),'[]'::jsonb),
    'ocupacao',coalesce((select jsonb_agg(
      jsonb_build_object('espaco',e.nome,'inicio',lower(r.periodo) at time zone fuso,'fim',upper(r.periodo) at time zone fuso)
      || case when gerir then jsonb_build_object('reserva',r.reserva_id,'ocorrencia',r.ocorrencia_id,
           'excecao',r.usa_excecao,'conflitos',cardinality(r.conflitos)) else '{}'::jsonb end
      order by lower(r.periodo),e.nome)
      from genesis_private.agenda_reservas r join genesis_private.igrejas_espacos e using(campus_id,espaco_id)
      where r.campus_id=campus_alvo and r.liberado_em is null
        and r.periodo && tstzrange(de::timestamp at time zone fuso,(ate+1)::timestamp at time zone fuso,'[)')),'[]'::jsonb));
end;
$$;

create function public.agenda_reservar(op uuid,campus_alvo uuid,ocorrencia uuid,dia date,espacos uuid[],
  montagem integer,desmontagem integer,duracao integer,justificativa text default null)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  item jsonb; alvo_espaco uuid; origem uuid; registro uuid; fonte text; fuso text;
  inicio timestamptz; fim timestamptz; periodo_novo tstzrange; conflitos uuid[];
  motivo text:=nullif(btrim(justificativa),''); compartilhavel boolean; com_excecao boolean;
  cmd jsonb:=jsonb_build_array(campus_alvo,ocorrencia,dia,espacos,montagem,desmontagem,duracao,motivo);
begin
  if not genesis_private.pode_gerir_agenda(campus_alvo) then
    raise exception 'Reservas indisponíveis para este campus' using errcode='42501';
  end if;
  if cardinality(espacos) is null or cardinality(espacos) not between 1 and 20
    or cardinality(espacos)<>(select count(distinct id) from unnest(espacos) id)
    or montagem is null or montagem not between 0 and 1440 or desmontagem is null or desmontagem not between 0 and 1440
    or char_length(motivo)>500 then
    raise exception 'Confira os ambientes, a preparação e a liberação' using errcode='22023';
  end if;
  registro:=genesis_private.iniciar('agenda_reservar',op,cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(hashtextextended('agenda-espacos:'||campus_alvo,0));
  select e into item from jsonb_array_elements(public.agenda_consultar(campus_alvo,dia,dia)->'ocorrencias') e
    where (e->>'id')::uuid=ocorrencia;
  if item is null or item->>'fonte' not in ('agenda','igrejas') or item->>'estado' in ('realizada','cancelada') or item->>'modalidade'='online' then
    raise exception 'Ocorrência indisponível para reserva de espaço' using errcode='22023';
  end if;
  fonte:=item->>'fonte';
  if fonte='agenda' then
    origem:=(item#>>'{edicao,atividade}')::uuid;
  else
    select t.tipo_id into origem from genesis_private.tipos_culto t where t.campus_id=campus_alvo
      and md5('igrejas:'||t.tipo_id||':'||dia)::uuid=ocorrencia;
  end if;
  inicio:=(item->>'inicio_utc')::timestamptz;
  if item->>'fim_utc' is not null then
    fim:=(item->>'fim_utc')::timestamptz;
  elsif duracao between 1 and 1440 then
    fim:=inicio+make_interval(mins=>duracao);
  end if;
  if origem is null or fim is null or inicio<=statement_timestamp() then
    raise exception 'Informe uma duração válida para uma ocorrência futura' using errcode='22023';
  end if;
  periodo_novo:=tstzrange(inicio-make_interval(mins=>montagem),fim+make_interval(mins=>desmontagem),'[)');
  foreach alvo_espaco in array espacos loop
    update genesis_private.igrejas_espacos e set guarda=e.guarda+1
      where e.espaco_id=alvo_espaco and e.campus_id=campus_alvo and e.ativo
      returning e.compartilhavel into compartilhavel;
    if not found then raise exception 'Espaço indisponível neste campus' using errcode='22023'; end if;
    select coalesce(array_agg(r.reserva_id),'{}') into conflitos from genesis_private.agenda_reservas r
      where r.espaco_id=alvo_espaco and r.liberado_em is null and r.periodo && periodo_novo;
    com_excecao:=not compartilhavel and cardinality(conflitos)>0;
    if com_excecao and not (motivo is not null and genesis_private.permite('gestao',campus_alvo)) then
      raise exception 'Um dos espaços já está ocupado no período solicitado' using errcode='23P01';
    end if;
    insert into genesis_private.agenda_reservas(campus_id,espaco_id,ocorrencia_id,fonte,origem_id,montagem,desmontagem,periodo,
      usa_excecao,justificativa,autoridade,conflitos,criado_por)
    values(campus_alvo,alvo_espaco,ocorrencia,fonte,origem,montagem,desmontagem,periodo_novo,
      com_excecao,case when com_excecao then motivo end,case when com_excecao then genesis_private.ator() end,
      conflitos,genesis_private.ator());
  end loop;
  perform genesis_private.auditar('agenda_reservar',op,cmd,'agenda_ocorrencia',ocorrencia,campus_alvo,null);
  return ocorrencia;
end;
$$;

create function public.agenda_liberar_reserva(op uuid,campus_alvo uuid,alvo uuid,motivo text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare registro uuid; cmd jsonb:=jsonb_build_array(campus_alvo,alvo,btrim(motivo));
begin
  if not genesis_private.pode_gerir_agenda(campus_alvo) then
    raise exception 'Reservas indisponíveis para este campus' using errcode='42501';
  end if;
  if nullif(btrim(motivo),'') is null or char_length(motivo)>300 then
    raise exception 'Informe o motivo da liberação' using errcode='22023';
  end if;
  registro:=genesis_private.iniciar('agenda_liberar_reserva',op,cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(hashtextextended('agenda-espacos:'||campus_alvo,0));
  update genesis_private.agenda_reservas r set liberado_em=statement_timestamp()
    where r.reserva_id=alvo and r.campus_id=campus_alvo and r.liberado_em is null
      and upper(r.periodo)>statement_timestamp() returning r.reserva_id into registro;
  if not found then raise exception 'Reserva indisponível para liberação' using errcode='22023'; end if;
  perform genesis_private.auditar('agenda_liberar_reserva',op,cmd,'agenda_reserva',registro,campus_alvo,null);
  return registro;
end;
$$;

create function genesis_private.agenda_revalidar_reservas() returns trigger
language plpgsql security definer set search_path=''
as $$
declare atividade genesis_private.agenda_atividades%rowtype; reserva record; faixa tstzrange; id uuid;
begin
  select * into strict atividade from genesis_private.agenda_atividades a where a.atividade_id=new.atividade_id;
  id:=md5('agenda:'||new.atividade_id||':'||new.data_original)::uuid;
  perform pg_advisory_xact_lock(hashtextextended('agenda-espacos:'||atividade.campus_id,0));
  if new.cancelada then
    update genesis_private.agenda_reservas set liberado_em=statement_timestamp()
      where ocorrencia_id=id and liberado_em is null;
  else
    for reserva in select r.*,e.compartilhavel,e.ativo from genesis_private.agenda_reservas r
      join genesis_private.igrejas_espacos e using(campus_id,espaco_id)
      where r.ocorrencia_id=id and r.liberado_em is null loop
      update genesis_private.igrejas_espacos set guarda=guarda+1 where espaco_id=reserva.espaco_id;
      faixa:=tstzrange((new.inicio_local at time zone atividade.fuso)-make_interval(mins=>reserva.montagem),
        (new.fim_local at time zone atividade.fuso)+make_interval(mins=>reserva.desmontagem),'[)');
      if not reserva.ativo or (not reserva.compartilhavel and exists(
        select 1 from genesis_private.agenda_reservas r where r.espaco_id=reserva.espaco_id and r.ocorrencia_id<>id
          and r.liberado_em is null and r.periodo && faixa
      )) then
        raise exception 'Novo horário conflita com uma reserva. Revise os espaços antes de reagendar' using errcode='23P01';
      end if;
      update genesis_private.agenda_reservas set liberado_em=statement_timestamp() where reserva_id=reserva.reserva_id;
      insert into genesis_private.agenda_reservas(campus_id,espaco_id,ocorrencia_id,fonte,origem_id,montagem,desmontagem,periodo,criado_por)
        values(reserva.campus_id,reserva.espaco_id,id,reserva.fonte,reserva.origem_id,reserva.montagem,reserva.desmontagem,faixa,new.autor);
    end loop;
  end if;
  return new;
end;
$$;
create trigger agenda_revalidar_reservas before insert on genesis_private.agenda_revisoes_ocorrencia
  for each row execute function genesis_private.agenda_revalidar_reservas();

create function genesis_private.igrejas_proteger_horario_reservado() returns trigger
language plpgsql security definer set search_path=''
as $$
begin
  if old.dia_semana is distinct from new.dia_semana or old.horario is distinct from new.horario or old.ativo is distinct from new.ativo then
    perform pg_advisory_xact_lock(hashtextextended('agenda-espacos:'||old.campus_id,0));
    if exists(select 1 from genesis_private.agenda_reservas r where r.fonte='igrejas'
      and r.origem_id=old.tipo_id and r.liberado_em is null and upper(r.periodo)>statement_timestamp()) then
      raise exception 'Libere as reservas futuras antes de alterar o horário recorrente de Igrejas' using errcode='23P01';
    end if;
  end if;
  return new;
end;
$$;
create trigger igrejas_proteger_horario_reservado before update on genesis_private.tipos_culto
  for each row execute function genesis_private.igrejas_proteger_horario_reservado();

revoke all on function genesis_private.agenda_revalidar_reservas(),genesis_private.igrejas_proteger_horario_reservado()
 from public,anon,authenticated,service_role;
revoke all on function public.igrejas_salvar_espaco(uuid,uuid,uuid,text,boolean,boolean),public.agenda_espacos(uuid,date,date),
  public.agenda_reservar(uuid,uuid,uuid,date,uuid[],integer,integer,integer,text),public.agenda_liberar_reserva(uuid,uuid,uuid,text)
  from public,anon,authenticated,service_role;
grant execute on function public.igrejas_salvar_espaco(uuid,uuid,uuid,text,boolean,boolean),public.agenda_espacos(uuid,date,date),
  public.agenda_reservar(uuid,uuid,uuid,date,uuid[],integer,integer,integer,text),public.agenda_liberar_reserva(uuid,uuid,uuid,text)
  to authenticated;
create table genesis_private.agenda_modelos (
 modelo_id uuid primary key default gen_random_uuid(),
 campus_id uuid not null references public.campus(campus_id),
 nome text not null check (char_length(btrim(nome)) between 1 and 120),
 duracao integer not null check (duracao between 1 and 1440),
 ativo boolean not null default true
);
create unique index agenda_modelos_nome on genesis_private.agenda_modelos(campus_id,lower(nome));
create table genesis_private.agenda_divulgacoes (
 ocorrencia_id uuid primary key,
 atividade_id uuid not null references genesis_private.agenda_atividades(atividade_id),
 data_original date not null,
 titulo text not null check (char_length(btrim(titulo)) between 1 and 140),
 descricao text not null check (char_length(descricao)<=600),
 publicada boolean not null,
 autor uuid not null references genesis_private.usuarios(usuario_id),
 alterada_em timestamptz not null default statement_timestamp()
);
create table genesis_private.agenda_compromissos (
 usuario_id uuid not null references genesis_private.usuarios(usuario_id),
 ocorrencia_id uuid not null,
 atividade_id uuid not null references genesis_private.agenda_atividades(atividade_id),
 data_original date not null,
 ativo boolean not null default true,
 primary key(usuario_id,ocorrencia_id)
);
create table genesis_private.agenda_avisos (
 usuario_id uuid not null,
 ocorrencia_id uuid not null,
 revisao integer not null,
 campus_id uuid not null references public.campus(campus_id),
 cancelada boolean not null,
 criado_em timestamptz not null default statement_timestamp(),
 lido_em timestamptz,
 primary key(usuario_id,ocorrencia_id,revisao),
 foreign key(usuario_id,ocorrencia_id) references genesis_private.agenda_compromissos(usuario_id,ocorrencia_id)
);
alter table genesis_private.agenda_modelos enable row level security;
alter table genesis_private.agenda_divulgacoes enable row level security;
alter table genesis_private.agenda_compromissos enable row level security;
alter table genesis_private.agenda_avisos enable row level security;
revoke all on table genesis_private.agenda_modelos,genesis_private.agenda_divulgacoes,
 genesis_private.agenda_compromissos,genesis_private.agenda_avisos from public,anon,authenticated,service_role;

create function public.agenda_modelos(campus_alvo uuid) returns jsonb
language sql stable security definer set search_path=''
as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',m.modelo_id,'nome',m.nome,'duracao',m.duracao,'ativo',m.ativo)
   order by m.nome),'[]'::jsonb)
 from genesis_private.agenda_modelos m
 where m.campus_id=campus_alvo and genesis_private.pode_gerir_agenda(campus_alvo)
$$;

create function public.agenda_salvar_modelo(op uuid,campus_alvo uuid,alvo uuid,nome text,duracao integer,ativo boolean)
returns uuid language plpgsql security definer set search_path=''
as $$
declare registro uuid; cmd jsonb:=jsonb_build_array(campus_alvo,alvo,btrim(nome),duracao,ativo);
begin
 if not genesis_private.pode_gerir_agenda(campus_alvo) then
   raise exception 'Modelos indisponíveis para este campus' using errcode='42501';
 end if;
 registro:=genesis_private.iniciar('agenda_salvar_modelo',op,cmd);
 if registro is not null then return registro; end if;
 if alvo is null then
   insert into genesis_private.agenda_modelos(campus_id,nome,duracao,ativo)
     values(campus_alvo,btrim(nome),duracao,ativo) returning modelo_id into registro;
 else
   update genesis_private.agenda_modelos m set nome=btrim(agenda_salvar_modelo.nome),
     duracao=agenda_salvar_modelo.duracao,ativo=agenda_salvar_modelo.ativo
   where m.campus_id=campus_alvo and m.modelo_id=alvo returning m.modelo_id into registro;
   if not found then raise exception 'Modelo indisponível' using errcode='22023'; end if;
 end if;
 perform genesis_private.auditar('agenda_salvar_modelo',op,cmd,'agenda_modelo',registro,campus_alvo,null);
 return registro;
end;
$$;

create function genesis_private.agenda_resolver(campus_alvo uuid,ocorrencia uuid,dia date)
returns jsonb language sql stable security definer set search_path=''
as $$
 select x from jsonb_array_elements(public.agenda_consultar(campus_alvo,dia,dia)->'ocorrencias') x
 where (x->>'id')::uuid=ocorrencia
$$;

create function public.agenda_divulgar(op uuid,campus_alvo uuid,ocorrencia uuid,dia date,titulo text,descricao text,publicar boolean)
returns uuid language plpgsql security definer set search_path=''
as $$
declare item jsonb; registro uuid; cmd jsonb:=jsonb_build_array(campus_alvo,ocorrencia,dia,btrim(titulo),btrim(descricao),publicar);
begin
 if not genesis_private.pode_gerir_agenda(campus_alvo) then
   raise exception 'Divulgação indisponível para este campus' using errcode='42501';
 end if;
 registro:=genesis_private.iniciar('agenda_divulgar',op,cmd);
 if registro is not null then return registro; end if;
 item:=genesis_private.agenda_resolver(campus_alvo,ocorrencia,dia);
 if item is null or item->>'fonte'<>'agenda' or publicar is null then
   raise exception 'Ocorrência indisponível para divulgação' using errcode='22023';
 end if;
 if publicar and (item->>'estado'<>'confirmada' or not exists(select 1 from genesis_private.agenda_atividades a
   where a.atividade_id=(item#>>'{edicao,atividade}')::uuid and a.visibilidade='campus')) then
   raise exception 'Publique somente ocorrências confirmadas e visíveis ao campus' using errcode='22023';
 end if;
 if publicar then
   insert into genesis_private.agenda_divulgacoes(ocorrencia_id,atividade_id,data_original,titulo,descricao,publicada,autor)
   values(ocorrencia,(item#>>'{edicao,atividade}')::uuid,(item#>>'{edicao,data_original}')::date,
     btrim(titulo),btrim(coalesce(descricao,'')),true,genesis_private.ator())
   on conflict(ocorrencia_id) do update set titulo=excluded.titulo,descricao=excluded.descricao,publicada=true,
     autor=excluded.autor,alterada_em=statement_timestamp();
 else
   update genesis_private.agenda_divulgacoes d set publicada=false,autor=genesis_private.ator(),alterada_em=statement_timestamp()
     where d.ocorrencia_id=ocorrencia;
 end if;
 perform genesis_private.auditar('agenda_divulgar',op,cmd,'agenda_ocorrencia',ocorrencia,campus_alvo,null);
 return ocorrencia;
end;
$$;

create function public.agenda_publica(de date,ate date) returns jsonb
language plpgsql stable security definer set search_path=''
as $$
begin
 if de is null or ate is null or ate<de or ate-de>70 then
   raise exception 'Período inválido' using errcode='22023';
 end if;
 return coalesce((
   select jsonb_agg(jsonb_build_object('titulo',d.titulo,'descricao',d.descricao,'campus',c.nome,
     'inicio',coalesce(r.inicio_local,d.data_original+a.inicio_local::time),'fuso',a.fuso)
     order by coalesce(r.inicio_local,d.data_original+a.inicio_local::time),d.titulo)
   from genesis_private.agenda_divulgacoes d join genesis_private.agenda_atividades a using(atividade_id)
   join public.campus c using(campus_id)
   left join lateral (
     select r1.inicio_local,r1.cancelada from genesis_private.agenda_revisoes_ocorrencia r1
     where r1.atividade_id=a.atividade_id and r1.data_original=d.data_original order by r1.revisao desc limit 1
   ) r on true
   where d.publicada and a.visibilidade='campus' and a.estado='confirmada' and c.ativo and not coalesce(r.cancelada,false)
     and coalesce(r.inicio_local::date,d.data_original) between de and ate
 ),'[]'::jsonb);
end;
$$;

-- Compromissos voluntários referenciam a ocorrência existente. A leitura é reavaliada a cada consulta.
create function public.agenda_seguir(campus_alvo uuid,ocorrencia uuid,dia date,seguir boolean)
returns void language plpgsql security definer set search_path=''
as $$
declare item jsonb; atividade uuid; id uuid:=genesis_private.ator();
begin
 if id is null or seguir is null then raise exception 'Conta indisponível' using errcode='42501'; end if;
 if not seguir then
   update genesis_private.agenda_compromissos s set ativo=false where s.usuario_id=id and s.ocorrencia_id=ocorrencia;
   return;
 end if;
 item:=genesis_private.agenda_resolver(campus_alvo,ocorrencia,dia);
 if item is null or item->>'fonte'<>'agenda' or item->>'estado' not in ('planejada','confirmada') then
   raise exception 'Ocorrência indisponível' using errcode='22023';
 end if;
 select a.atividade_id into atividade from genesis_private.agenda_atividades a
 where a.campus_id=campus_alvo and a.visibilidade='campus'
   and md5('agenda:'||a.atividade_id||':'||coalesce(item#>>'{edicao,data_original}',dia::text))::uuid=ocorrencia;
 if atividade is null then
   select r.atividade_id into atividade from genesis_private.agenda_revisoes_ocorrencia r
   join genesis_private.agenda_atividades a using(atividade_id)
   where r.inicio_local::date=dia and a.campus_id=campus_alvo and a.visibilidade='campus'
     and md5('agenda:'||r.atividade_id||':'||r.data_original)::uuid=ocorrencia limit 1;
 end if;
 if atividade is null then raise exception 'Ocorrência indisponível' using errcode='22023'; end if;
 insert into genesis_private.agenda_compromissos(usuario_id,ocorrencia_id,atividade_id,data_original)
 values(id,ocorrencia,atividade,coalesce((item#>>'{edicao,data_original}')::date,
   (select r.data_original from genesis_private.agenda_revisoes_ocorrencia r where r.atividade_id=atividade
     and md5('agenda:'||r.atividade_id||':'||r.data_original)::uuid=ocorrencia limit 1),dia))
 on conflict(usuario_id,ocorrencia_id) do update set ativo=true;
end;
$$;

create function public.agenda_minha(campus_alvo uuid) returns jsonb
language plpgsql stable security definer set search_path=''
as $$
declare id uuid:=genesis_private.ator();
begin
 if not genesis_private.pode_consultar_mapa(campus_alvo) then
   raise exception 'Agenda indisponível para este campus' using errcode='42501';
 end if;
 return jsonb_build_object(
  'compromissos',coalesce((select jsonb_agg(jsonb_build_object('id',s.ocorrencia_id) order by s.ocorrencia_id)
    from genesis_private.agenda_compromissos s join genesis_private.agenda_atividades a using(atividade_id)
    where s.usuario_id=id and s.ativo and a.campus_id=campus_alvo and a.visibilidade='campus'),'[]'::jsonb),
  'avisos',coalesce((select jsonb_agg(jsonb_build_object('id',n.ocorrencia_id,'revisao',n.revisao,
     'cancelada',n.cancelada,'data',n.criado_em) order by n.criado_em desc)
    from (select n.* from genesis_private.agenda_avisos n
      join genesis_private.agenda_compromissos s using(usuario_id,ocorrencia_id)
      join genesis_private.agenda_atividades a using(atividade_id)
      where n.usuario_id=id and s.ativo and n.campus_id=campus_alvo and a.visibilidade='campus'
        and n.lido_em is null order by n.criado_em desc limit 30) n),'[]'::jsonb));
end;
$$;

create function public.agenda_marcar_aviso(ocorrencia uuid,revisao_alvo integer)
returns void language sql security definer set search_path=''
as $$
 update genesis_private.agenda_avisos n set lido_em=statement_timestamp()
 where n.usuario_id=genesis_private.ator() and n.ocorrencia_id=ocorrencia and n.revisao=revisao_alvo
   and n.lido_em is null and genesis_private.pode_consultar_mapa(n.campus_id)
$$;

create function genesis_private.agenda_notificar_ocorrencia() returns trigger
language plpgsql security definer set search_path=''
as $$
begin
 insert into genesis_private.agenda_avisos(usuario_id,ocorrencia_id,revisao,campus_id,cancelada)
 select s.usuario_id,s.ocorrencia_id,new.revisao,a.campus_id,new.cancelada
 from genesis_private.agenda_compromissos s join genesis_private.agenda_atividades a using(atividade_id)
 where s.atividade_id=new.atividade_id and s.data_original=new.data_original and s.ativo and a.visibilidade='campus'
 on conflict do nothing;
 return new;
end;
$$;
create trigger agenda_notificar_ocorrencia after insert on genesis_private.agenda_revisoes_ocorrencia
 for each row execute function genesis_private.agenda_notificar_ocorrencia();

revoke all on function genesis_private.agenda_resolver(uuid,uuid,date),genesis_private.agenda_notificar_ocorrencia()
 from public,anon,authenticated,service_role;
revoke all on function public.agenda_modelos(uuid),public.agenda_salvar_modelo(uuid,uuid,uuid,text,integer,boolean),
 public.agenda_divulgar(uuid,uuid,uuid,date,text,text,boolean),public.agenda_publica(date,date),
 public.agenda_seguir(uuid,uuid,date,boolean),public.agenda_minha(uuid),public.agenda_marcar_aviso(uuid,integer)
 from public,anon,authenticated,service_role;
grant execute on function public.agenda_modelos(uuid),public.agenda_salvar_modelo(uuid,uuid,uuid,text,integer,boolean),
 public.agenda_divulgar(uuid,uuid,uuid,date,text,text,boolean),public.agenda_seguir(uuid,uuid,date,boolean),
 public.agenda_minha(uuid),public.agenda_marcar_aviso(uuid,integer) to authenticated;
grant execute on function public.agenda_publica(date,date) to anon,authenticated;

create table genesis_private.agenda_celebracoes_especiais (
 tipo_culto_id uuid not null references genesis_private.tipos_culto(tipo_id),
 dia date not null,
 revisao integer not null,
 nome text not null check (char_length(btrim(nome)) between 1 and 140),
 motivo text not null check (char_length(btrim(motivo)) between 1 and 300),
 autor uuid not null references genesis_private.usuarios(usuario_id),
 alterada_em timestamptz not null default statement_timestamp(),
 primary key(tipo_culto_id,dia,revisao)
);
alter table genesis_private.agenda_celebracoes_especiais enable row level security;
revoke all on table genesis_private.agenda_celebracoes_especiais from public,anon,authenticated,service_role;

create function public.agenda_celebracao_especial(op uuid,campus_alvo uuid,ocorrencia uuid,dia date,nome text,motivo text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare item jsonb; origem uuid; anterior uuid; cmd jsonb:=jsonb_build_array(campus_alvo,ocorrencia,dia,btrim(nome),btrim(motivo));
begin
 if not genesis_private.pode_gerir_agenda(campus_alvo) then
   raise exception 'Celebração indisponível para este campus' using errcode='42501';
 end if;
 anterior:=genesis_private.iniciar('agenda_celebracao_especial',op,cmd);
 if anterior is not null then return anterior; end if;
 item:=genesis_private.agenda_resolver(campus_alvo,ocorrencia,dia);
 if item is null or item->>'fonte'<>'igrejas' or (item->>'inicio_utc')::timestamptz<=statement_timestamp() then
   raise exception 'Escolha uma celebração futura de Igrejas' using errcode='22023';
 end if;
 select t.tipo_id into strict origem from genesis_private.tipos_culto t
 where t.campus_id=campus_alvo and md5('igrejas:'||t.tipo_id||':'||dia)::uuid=ocorrencia for update;
 insert into genesis_private.agenda_celebracoes_especiais(tipo_culto_id,dia,revisao,nome,motivo,autor)
 select origem,agenda_celebracao_especial.dia,coalesce(max(e.revisao),0)+1,btrim(agenda_celebracao_especial.nome),btrim(agenda_celebracao_especial.motivo),genesis_private.ator()
 from genesis_private.agenda_celebracoes_especiais e where e.tipo_culto_id=origem and e.dia=agenda_celebracao_especial.dia;
 perform genesis_private.auditar('agenda_celebracao_especial',op,cmd,'agenda_ocorrencia',ocorrencia,campus_alvo,null);
 return ocorrencia;
end;
$$;

create function public.agenda_publico_realizado(campus_alvo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path=''
as $$
begin
 if not genesis_private.permite('gestao',campus_alvo) or campus_alvo is null then return '{}'::jsonb; end if;
 if de is null or ate is null or ate<de or ate-de>70 then raise exception 'Período inválido' using errcode='22023'; end if;
 return coalesce((select jsonb_object_agg(o.id,jsonb_build_object(
    'total',o.total,'visitantes',o.visitantes,'criancas',o.criancas))
   from (select md5('igrejas:'||r.tipo_id||':'||r.data_culto)::uuid as id,max(r.total_pessoas) as total,
       max(r.visitantes) as visitantes,max(r.total_criancas) as criancas
     from genesis_private.cultos_realizados r
     join genesis_private.tipos_culto t using(tipo_id,campus_id)
     where r.campus_id=campus_alvo and r.data_culto between de and ate
       and r.horario=t.horario and t.dia_semana=extract(dow from r.data_culto)
     group by r.tipo_id,r.data_culto having count(*)=1) o),'{}'::jsonb);
end;
$$;

create function public.painel_genesianos(campus_alvo uuid) returns jsonb
language plpgsql stable security definer set search_path=''
as $$
declare hoje date;
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Painel indisponível para este campus' using errcode='42501';
 end if;
 select (statement_timestamp() at time zone c.fuso_iana)::date into strict hoje
 from public.campus c where c.campus_id=campus_alvo;
 return (
  with panorama as (
    select p.nome,p.situacao,d.nascimento,d.responsavel_pessoa_id,d.email_contato,d.escolaridade
    from public.listar_pessoas_campus(campus_alvo) p
    left join genesis_private.cadastro_pessoal d on d.pessoa_id=p.pessoa_id
    where p.situacao in ('genesiano','genesiano_membro')
  )
  select jsonb_build_object(
    'total',count(*),'batizados',count(*) filter(where situacao='genesiano_membro'),
    'menores_vinculados',count(*) filter(where nascimento>hoje-interval '18 years' and responsavel_pessoa_id is not null),
    'sem_ficha',count(*) filter(where nascimento is null),
    'sem_email',count(*) filter(where nascimento is not null and nullif(btrim(email_contato),'') is null),
    'sem_escolaridade',count(*) filter(where nascimento is not null and nullif(btrim(escolaridade),'') is null),
    'aniversariantes',coalesce(jsonb_agg(jsonb_build_object('nome',nome,'dia',extract(day from nascimento))
      order by extract(day from nascimento),nome) filter (where extract(month from nascimento)=extract(month from hoje)),'[]'::jsonb),
    'mes',extract(month from hoje))
  from panorama
 );
end;
$$;
revoke all on function public.agenda_celebracao_especial(uuid,uuid,uuid,date,text,text),
 public.agenda_publico_realizado(uuid,date,date),public.painel_genesianos(uuid) from public,anon,authenticated,service_role;
grant execute on function public.agenda_celebracao_especial(uuid,uuid,uuid,date,text,text),
 public.agenda_publico_realizado(uuid,date,date),public.painel_genesianos(uuid) to authenticated;

with processo as (
  insert into genesis_private.processos_institucionais(codigo,nome,organizacao_id,classificacao)
  select 'agenda-institucional','Fluxo da Agenda institucional',o.organizacao_id,'genesianos'
  from public.organizacoes o where exists(select 1 from public.campus c where c.organizacao_id=o.organizacao_id and c.ativo)
  limit 1 returning processo_id
)
insert into genesis_private.versoes_processo(processo_id,versao,estado,conteudo)
select processo_id,1,'referencia',$fluxo$
{
 "descricao":"Fluxo institucional da Agenda segundo o Adendo 04.",
 "caminhos":[
  {"nome":"Atividade institucional","etapas":["Criação da atividade","Identificação da recorrência","Definição de horários","Verificação de espaços e competências","Aprovação quando necessária","Confirmação e publicação conforme a visibilidade","Necessidades ministeriais e futuras escalas","Realização ou cancelamento","Histórico"]},
  {"nome":"Conflito de espaço","etapas":["Identificação dos horários de montagem e liberação","Detecção da sobreposição","Troca do ambiente, compartilhamento autorizado ou tratamento da exceção","Registro da decisão e do histórico"]}
 ],
 "orientacoes":["As ocorrências mantêm a identidade quando são reagendadas.","O cancelamento libera as reservas e gera aviso a quem acompanha a ocorrência.","A distribuição de pessoas será tratada no módulo Escalas de Serviço."]
}
$fluxo$::jsonb from processo;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,
 versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('agenda-institucional','Organização de Igrejas','Cadastro de ambientes, reservas, conflitos e liberação no cancelamento.','Procedimento de espaços e reservas','0.5.0-rc.6','0.5.0-rc.7','A designar',date '2026-12-02'),
 ('agenda-institucional','Agenda institucional','Modelos, celebrações especiais, divulgação e avisos de compromissos.','Fluxo da Agenda institucional','0.5.0-rc.6','0.5.0-rc.7','A designar',date '2026-12-02'),
 ('nomenclatura-genesianos','Gestão de Genesianos','Painel de aniversariantes e indicadores de completude cadastral.','Gestão de Genesianos e Qualidade Cadastral','0.5.0-rc.6','0.5.0-rc.7','A designar',date '2026-12-02');

create or replace function public.agenda_consultar(campus_alvo uuid, de date, ate date) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare igreja public.campus%rowtype; gerir boolean;
begin
  if not genesis_private.pode_consultar_mapa(campus_alvo) then
    raise exception 'Agenda indisponível para este campus' using errcode='42501';
  end if;
  if de is null or ate is null or ate<de or ate-de>70 then
    raise exception 'Período inválido para consulta da agenda' using errcode='22023';
  end if;
  select * into strict igreja from public.campus c where c.campus_id=campus_alvo;
  gerir:=genesis_private.pode_gerir_agenda(campus_alvo);
  return jsonb_build_object('campus',igreja.nome,'fuso',igreja.fuso_iana,
    'hoje',(statement_timestamp() at time zone igreja.fuso_iana)::date,'gerir',gerir,
    'tipos',coalesce((select jsonb_agg(jsonb_build_object('id',t.tipo_id,'nome',t.nome,'ativo',t.ativo,
       'celebracao',t.referencia='celebracao','disponivel',t.ativo and t.referencia is distinct from 'atendimento') order by t.nome)
       from genesis_private.agenda_tipos t where t.campus_id=campus_alvo and gerir),'[]'::jsonb),
    'ocorrencias',coalesce((
      with dias as (
        select d::date as data from generate_series(de::timestamp,ate::timestamp,interval '1 day') d
      ), candidato as (
        select d.data as dia, a.atividade_id::text as origem, 'agenda'::text as fonte, a.titulo, t.nome as tipo,
          a.descricao,a.modalidade,case when r.cancelada then 'cancelada' else a.estado end as estado,a.fuso,
          coalesce(r.inicio_local,d.data + a.inicio_local::time) as inicio,
          coalesce(r.fim_local,d.data + a.inicio_local::time + (a.fim_local-a.inicio_local)) as fim,
          coalesce(r.revisao,0) as versao, a.visibilidade
        from genesis_private.agenda_atividades a
        join genesis_private.agenda_tipos t using (tipo_id,campus_id)
        cross join lateral (
          select data from dias
          union select alteracao.data_original from genesis_private.agenda_revisoes_ocorrencia alteracao
            where alteracao.atividade_id=a.atividade_id
              and alteracao.inicio_local>=de::timestamp and alteracao.inicio_local<(ate+1)::timestamp
        ) d
        left join lateral (
          select * from genesis_private.agenda_revisoes_ocorrencia r
          where r.atividade_id=a.atividade_id and r.data_original=d.data order by r.revisao desc limit 1
        ) r on true
        cross join lateral (select genesis_private.agenda_indice(a.inicio_local::date,d.data,a.frequencia,a.intervalo) as i) indice
        where a.campus_id=campus_alvo
          and (gerir or (a.visibilidade='campus' and a.estado in ('planejada','confirmada','realizada','cancelada')))
          and indice.i is not null and (a.limite_dia is null or d.data<=a.limite_dia)
          and genesis_private.agenda_no_limite(a.inicio_local::date,d.data,a.frequencia,indice.i,a.limite_quantidade)
        union all
        select d.data,t.tipo_id::text,'igrejas',coalesce(especial.nome,t.nome),'Celebrações','','presencial','planejada',
          igreja.fuso_iana,d.data+t.horario,null::timestamp,0,'campus'
        from genesis_private.tipos_culto t cross join dias d
        left join lateral (
          select e.nome from genesis_private.agenda_celebracoes_especiais e
          where e.tipo_culto_id=t.tipo_id and e.dia=d.data order by e.revisao desc limit 1
        ) especial on true
        where t.campus_id=campus_alvo and t.ativo and t.horario is not null
          and t.dia_semana=extract(dow from d.data)
        union all
        select d.data,g.gc_id::text,'gcs',g.nome,'Grupos de Crescimento','','presencial','planejada',
          igreja.fuso_iana,d.data+g.horario,null::timestamp,0,'gestao'
        from genesis_private.gcs g cross join dias d
        where g.campus_id=campus_alvo and g.ativo and g.dia_semana=extract(dow from d.data)
          and genesis_private.permite('gestao',campus_alvo)
      )
      select jsonb_agg(jsonb_build_object(
        'id',md5(x.fonte||':'||x.origem||':'||x.dia::text)::uuid,'fonte',x.fonte,'titulo',x.titulo,
        'edicao',case when gerir and x.fonte='agenda' then jsonb_build_object(
          'atividade',x.origem,'data_original',x.dia,'versao',x.versao) end,
        'visibilidade',x.visibilidade,'tipo',x.tipo,'descricao',x.descricao,'modalidade',x.modalidade,'estado',x.estado,
        'inicio_local',x.inicio,'fim_local',x.fim,'inicio_utc',x.inicio at time zone x.fuso,
        'fim_utc',x.fim at time zone x.fuso
      ) order by x.inicio,x.titulo,x.origem)
      from candidato x
      where x.inicio::date between de and ate
        and (x.inicio at time zone x.fuso) at time zone x.fuso=x.inicio
        and (x.fim is null or (x.fim at time zone x.fuso) at time zone x.fuso=x.fim)
    ),'[]'::jsonb));
end;
$$;
