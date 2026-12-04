set local lock_timeout='3s';
set local statement_timeout='40s';
-- Origem: 20261202204907_agenda_inicial_e_genesianos.sql
create table genesis_private.agenda_tipos (
  tipo_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  referencia text,
  nome text not null check (char_length(btrim(nome)) between 1 and 100),
  ativo boolean not null default true,
  unique(campus_id, referencia),
  unique(campus_id, tipo_id)
);
create unique index agenda_tipos_nome_local on genesis_private.agenda_tipos(campus_id, lower(nome));

create table genesis_private.agenda_atividades (
  atividade_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  tipo_id uuid not null,
  titulo text not null check (char_length(btrim(titulo)) between 1 and 140),
  descricao text not null check (char_length(descricao) <= 1500),
  modalidade text not null check (modalidade in ('presencial','online','hibrida')),
  inicio_local timestamp not null,
  fim_local timestamp not null,
  fuso text not null,
  frequencia text not null check (frequencia in ('unica','diaria','semanal','quinzenal','mensal','anual','personalizada')),
  intervalo smallint not null default 1 check (intervalo between 1 and 366),
  limite_dia date,
  limite_quantidade smallint check (limite_quantidade between 1 and 1000),
  estado text not null check (estado in ('rascunho','planejada','confirmada','realizada','cancelada')),
  visibilidade text not null check (visibilidade in ('campus','gestao')),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  foreign key (campus_id,tipo_id) references genesis_private.agenda_tipos(campus_id,tipo_id),
  check (fim_local > inicio_local and fim_local-inicio_local <= interval '7 days'),
  check (limite_dia is null or limite_dia >= inicio_local::date),
  check (limite_dia is null or limite_quantidade is null),
  check (frequencia <> 'unica' or (limite_dia is null and limite_quantidade is null))
);
create index agenda_atividades_campus_inicio on genesis_private.agenda_atividades(campus_id,inicio_local);
alter table genesis_private.agenda_tipos enable row level security;
alter table genesis_private.agenda_atividades enable row level security;
revoke all on table genesis_private.agenda_tipos, genesis_private.agenda_atividades from public, anon, authenticated, service_role;

insert into genesis_private.agenda_tipos(campus_id,referencia,nome)
select c.campus_id, t.codigo, t.nome from public.campus c
cross join (values ('celebracao','Celebrações'),('formacao','Formações'),('evento','Eventos'),('gc','Grupos de Crescimento'),
 ('reuniao','Reuniões'),('ensaio','Ensaios'),('acao_externa','Ações externas'),('atendimento','Atendimentos')) t(codigo,nome)
where c.ativo;

create function genesis_private.pode_gerir_agenda(campus_alvo uuid) returns boolean
language sql stable security definer set search_path = ''
as $$
  select genesis_private.pode_consultar_mapa(campus_alvo)
    and genesis_private.pessoas_admin(campus_alvo)
$$;

create function public.agenda_salvar_tipo(op uuid, campus_alvo uuid, alvo uuid, nome text, ativo boolean) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare registro uuid; nome_limpo text:=nullif(btrim(nome),''); cmd jsonb:=jsonb_build_array(campus_alvo,alvo,nome_limpo,ativo);
begin
  if not genesis_private.pode_gerir_agenda(campus_alvo) then
    raise exception 'Gestão da agenda indisponível para este campus' using errcode='42501';
  end if;
  if nome_limpo is null or char_length(nome_limpo)>100 or ativo is null then
    raise exception 'Informe um nome válido para o tipo' using errcode='22023';
  end if;
  registro:=genesis_private.iniciar('agenda_salvar_tipo',op,cmd);
  if registro is not null then return registro; end if;
  if alvo is null then
    insert into genesis_private.agenda_tipos(campus_id,nome,ativo)
      values(campus_alvo,nome_limpo,ativo) returning tipo_id into registro;
  else
    update genesis_private.agenda_tipos t set nome=nome_limpo, ativo=agenda_salvar_tipo.ativo
      where t.campus_id=campus_alvo and t.tipo_id=alvo returning t.tipo_id into registro;
    if not found then raise exception 'Tipo indisponível' using errcode='22023'; end if;
  end if;
  perform genesis_private.auditar('agenda_salvar_tipo',op,cmd,'agenda_tipo',registro,campus_alvo,null);
  return registro;
end;
$$;

create function public.agenda_criar_atividade(op uuid,campus_alvo uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  registro uuid; tipo uuid; fuso_campus text; inicio timestamp; fim timestamp;
  frequencia text:=dados->>'frequencia'; recorrencia_dias integer:=coalesce((dados->>'intervalo')::int,1);
  limite_dia date:=nullif(dados->>'limite_dia','')::date; limite_quantidade integer:=nullif(dados->>'limite_quantidade','')::int;
  visibilidade text:=dados->>'visibilidade'; estado text:=dados->>'estado';
  cmd jsonb:=jsonb_build_array(campus_alvo,dados);
begin
  if not genesis_private.pode_gerir_agenda(campus_alvo) then
    raise exception 'Gestão da agenda indisponível para este campus' using errcode='42501';
  end if;
  registro:=genesis_private.iniciar('agenda_criar_atividade',op,cmd);
  if registro is not null then return registro; end if;
  select c.fuso_iana into strict fuso_campus from public.campus c where c.campus_id=campus_alvo;
  select t.tipo_id into tipo from genesis_private.agenda_tipos t
    where t.tipo_id=(dados->>'tipo_id')::uuid and t.campus_id=campus_alvo and t.ativo
      and t.referencia is distinct from 'atendimento';
  if tipo is null or estado not in ('rascunho','planejada','confirmada') then
    raise exception 'Escolha um tipo ativo compatível e uma situação inicial' using errcode='22023';
  end if;
  if coalesce(dados->>'inicio','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$'
    or coalesce(dados->>'fim','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' then
    raise exception 'Informe a data e o horário locais' using errcode='22023';
  end if;
  inicio:=(dados->>'inicio')::timestamp; fim:=(dados->>'fim')::timestamp;
  if (inicio at time zone fuso_campus) at time zone fuso_campus <> inicio
    or (fim at time zone fuso_campus) at time zone fuso_campus <> fim then
    raise exception 'Selecione um horário existente no fuso do campus' using errcode='22023';
  end if;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,
    fuso,frequencia,intervalo,limite_dia,limite_quantidade,estado,visibilidade,autor)
  values(campus_alvo,tipo,btrim(dados->>'titulo'),btrim(coalesce(dados->>'descricao','')),dados->>'modalidade',inicio,fim,
    fuso_campus,frequencia,case when frequencia='personalizada' then recorrencia_dias else 1 end,limite_dia,limite_quantidade,
    estado,visibilidade,genesis_private.ator()) returning atividade_id into registro;
  perform genesis_private.auditar('agenda_criar_atividade',op,cmd,'agenda_atividade',registro,campus_alvo,null);
  return registro;
end;
$$;

create function genesis_private.agenda_indice(origem date, alvo date, freq text, passo integer) returns integer
language sql immutable strict set search_path = ''
as $$
  select case
    when alvo < origem then null
    when freq='unica' then case when alvo=origem then 0 end
    when freq='diaria' then alvo-origem
    when freq='semanal' and (alvo-origem)%7=0 then (alvo-origem)/7
    when freq='quinzenal' and (alvo-origem)%14=0 then (alvo-origem)/14
    when freq='personalizada' and (alvo-origem)%passo=0 then (alvo-origem)/passo
    when freq='mensal' and extract(day from alvo)=extract(day from origem)
      then ((extract(year from alvo)-extract(year from origem))*12+extract(month from alvo)-extract(month from origem))::int
    when freq='anual' and extract(month from alvo)=extract(month from origem) and extract(day from alvo)=extract(day from origem)
      then (extract(year from alvo)-extract(year from origem))::int
  end
$$;

create function genesis_private.agenda_no_limite(origem date, alvo date, freq text, indice integer, quantidade integer)
returns boolean language sql immutable set search_path = ''
as $$
  select case
    when quantidade is null then true
    when indice < quantidade then true
    when freq='mensal' and indice<2*quantidade then (
      select count(*)<=quantidade from generate_series(0,indice) i
      cross join lateral (select (date_trunc('month',origem::timestamp) + make_interval(months=>i))::date as mes) d
      where extract(month from d.mes + (extract(day from origem)::int-1)) = extract(month from d.mes)
    )
    when freq='anual' and extract(month from origem)=2 and extract(day from origem)=29 then (
      select ((extract(year from alvo)::int/4)-(extract(year from origem)::int-1)/4)
           - ((extract(year from alvo)::int/100)-(extract(year from origem)::int-1)/100)
           + ((extract(year from alvo)::int/400)-(extract(year from origem)::int-1)/400) <= quantidade
    )
    else false
  end
$$;

create table genesis_private.agenda_revisoes_ocorrencia (
  atividade_id uuid not null references genesis_private.agenda_atividades(atividade_id),
  data_original date not null,
  revisao integer not null,
  inicio_local timestamp not null,
  fim_local timestamp not null,
  cancelada boolean not null,
  motivo text not null check (char_length(btrim(motivo)) between 1 and 300),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  alterada_em timestamptz not null default statement_timestamp(),
  primary key(atividade_id,data_original,revisao)
);
create index agenda_revisoes_data on genesis_private.agenda_revisoes_ocorrencia(atividade_id,inicio_local);
alter table genesis_private.agenda_revisoes_ocorrencia enable row level security;
revoke all on table genesis_private.agenda_revisoes_ocorrencia from public, anon, authenticated, service_role;

create function public.agenda_revisar_ocorrencia(
  op uuid,campus_alvo uuid,alvo uuid,data_original date,versao integer,dados jsonb
) returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  atividade genesis_private.agenda_atividades%rowtype;
  anterior genesis_private.agenda_revisoes_ocorrencia%rowtype;
  identificador uuid; ultima uuid; ordem integer; inicio timestamp; fim timestamp;
  inicio_novo timestamp; fim_novo timestamp; cancelar boolean:=(dados->>'cancelar')::boolean;
  motivo text:=nullif(btrim(dados->>'motivo'),'');
  cmd jsonb:=jsonb_build_array(campus_alvo,alvo,data_original,versao,dados);
begin
  if not genesis_private.pode_gerir_agenda(campus_alvo) then
    raise exception 'Gestão da agenda indisponível para este campus' using errcode='42501';
  end if;
  ultima:=genesis_private.iniciar('agenda_revisar_ocorrencia',op,cmd);
  if ultima is not null then return ultima; end if;
  select * into atividade from genesis_private.agenda_atividades a
    where a.atividade_id=alvo and a.campus_id=campus_alvo for update;
  if not found or atividade.estado in ('realizada','cancelada') then
    raise exception 'Ocorrência indisponível para alteração' using errcode='22023';
  end if;
  ordem:=genesis_private.agenda_indice(atividade.inicio_local::date,data_original,atividade.frequencia,atividade.intervalo);
  if ordem is null or (atividade.limite_dia is not null and data_original>atividade.limite_dia)
    or not genesis_private.agenda_no_limite(atividade.inicio_local::date,data_original,atividade.frequencia,ordem,atividade.limite_quantidade)
    or cancelar is null or motivo is null or char_length(motivo)>300 then
    raise exception 'Confira a ocorrência e a justificativa' using errcode='22023';
  end if;
  select * into anterior from genesis_private.agenda_revisoes_ocorrencia r
    where r.atividade_id=alvo and r.data_original=agenda_revisar_ocorrencia.data_original
    order by r.revisao desc limit 1;
  if coalesce(anterior.revisao,0) is distinct from versao or anterior.cancelada then
    raise exception 'A ocorrência foi alterada. Atualize a consulta' using errcode='40001';
  end if;
  inicio:=coalesce(anterior.inicio_local,data_original+atividade.inicio_local::time);
  fim:=coalesce(anterior.fim_local,inicio+(atividade.fim_local-atividade.inicio_local));
  if (inicio at time zone atividade.fuso)<=statement_timestamp() then
    raise exception 'Ocorrências passadas são preservadas' using errcode='22023';
  end if;
  if cancelar then
    inicio_novo:=inicio;
    fim_novo:=fim;
  else
    inicio_novo:=(dados->>'inicio')::timestamp;
    fim_novo:=(dados->>'fim')::timestamp;
    if inicio_novo is null or fim_novo is null or fim_novo<=inicio_novo
      or fim_novo-inicio_novo>interval '7 days'
      or (inicio_novo at time zone atividade.fuso)<=statement_timestamp()
      or (inicio_novo at time zone atividade.fuso) at time zone atividade.fuso<>inicio_novo
      or (fim_novo at time zone atividade.fuso) at time zone atividade.fuso<>fim_novo then
      raise exception 'Informe horários futuros válidos no fuso do campus' using errcode='22023';
    end if;
  end if;
  insert into genesis_private.agenda_revisoes_ocorrencia(atividade_id,data_original,revisao,inicio_local,fim_local,cancelada,motivo,autor)
    values(alvo,data_original,versao+1,inicio_novo,fim_novo,cancelar,motivo,genesis_private.ator());
  identificador:=md5('agenda:'||alvo::text||':'||data_original::text)::uuid;
  perform genesis_private.auditar('agenda_revisar_ocorrencia',op,cmd,'agenda_ocorrencia',identificador,campus_alvo,null);
  return identificador;
end;
$$;

create function public.agenda_consultar(campus_alvo uuid, de date, ate date) returns jsonb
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
       'disponivel',t.ativo and t.referencia is distinct from 'atendimento') order by t.nome)
       from genesis_private.agenda_tipos t where t.campus_id=campus_alvo and gerir),'[]'::jsonb),
    'ocorrencias',coalesce((
      with dias as (
        select d::date as data from generate_series(de::timestamp,ate::timestamp,interval '1 day') d
      ), candidato as (
        select d.data as dia, a.atividade_id::text as origem, 'agenda'::text as fonte, a.titulo, t.nome as tipo,
          a.descricao,a.modalidade,case when r.cancelada then 'cancelada' else a.estado end as estado,a.fuso,
          coalesce(r.inicio_local,d.data + a.inicio_local::time) as inicio,
          coalesce(r.fim_local,d.data + a.inicio_local::time + (a.fim_local-a.inicio_local)) as fim,
          coalesce(r.revisao,0) as versao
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
        select d.data,t.tipo_id::text,'igrejas',t.nome,'Celebrações','','presencial','planejada',
          igreja.fuso_iana,d.data+t.horario,null::timestamp,0
        from genesis_private.tipos_culto t cross join dias d
        where t.campus_id=campus_alvo and t.ativo and t.horario is not null
          and t.dia_semana=extract(dow from d.data)
      )
      select jsonb_agg(jsonb_build_object(
        'id',md5(x.fonte||':'||x.origem||':'||x.dia::text)::uuid,'fonte',x.fonte,'titulo',x.titulo,
        'edicao',case when gerir and x.fonte='agenda' then jsonb_build_object(
          'atividade',x.origem,'data_original',x.dia,'versao',x.versao) end,
        'tipo',x.tipo,'descricao',x.descricao,'modalidade',x.modalidade,'estado',x.estado,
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

revoke all on function genesis_private.pode_gerir_agenda(uuid),
  genesis_private.agenda_indice(date,date,text,integer),
  genesis_private.agenda_no_limite(date,date,text,integer,integer) from public, anon, authenticated, service_role;
revoke all on function public.agenda_salvar_tipo(uuid,uuid,uuid,text,boolean),
  public.agenda_criar_atividade(uuid,uuid,jsonb), public.agenda_revisar_ocorrencia(uuid,uuid,uuid,date,integer,jsonb),
  public.agenda_consultar(uuid,date,date) from public, anon, authenticated, service_role;
grant execute on function public.agenda_salvar_tipo(uuid,uuid,uuid,text,boolean),
  public.agenda_criar_atividade(uuid,uuid,jsonb), public.agenda_revisar_ocorrencia(uuid,uuid,uuid,date,integer,jsonb),
  public.agenda_consultar(uuid,date,date) to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,
  versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('agenda-institucional','Organização de Igrejas','A Agenda passou a consultar os horários de cultos já cadastrados.','Organização de Igrejas e Celebrações','0.5.0-rc.5','0.5.0-rc.6','A designar',date '2026-12-02'),
 ('nomenclatura-genesianos','Gestão de Genesianos','O módulo passou a se chamar Genesianos na interface.','Navegação institucional e Gestão de Genesianos','0.5.0-rc.5','0.5.0-rc.6','A designar',date '2026-12-02');

-- Origem: 20261202210616_agenda_continuidade_rc7.sql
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

-- Origem: 20261202213741_modo_genesiano_gc_escalas_rc8.sql
create table genesis_private.sessoes_modo_genesiano (
 sessao_id uuid primary key references auth.sessions(id) on delete cascade,
 ativada_em timestamptz not null default statement_timestamp()
);
alter table genesis_private.sessoes_modo_genesiano enable row level security;
revoke all on genesis_private.sessoes_modo_genesiano from public,anon,authenticated,service_role;

create function genesis_private.modo_genesiano_ativo() returns boolean
language sql stable security definer set search_path=''
as $$
 select exists(select 1 from genesis_private.sessoes_modo_genesiano m
 join auth.sessions s on s.id=m.sessao_id
 where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid())
$$;

create function genesis_private.sessao_elegivel_para_modo() returns uuid
language sql stable security definer set search_path=''
as $$
 select s.id from auth.sessions s
 where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
  and coalesce(auth.jwt()->>'aal','') in ('aal1','aal2')
  and (s.not_after is null or s.not_after>statement_timestamp())
  and exists(select 1 from genesis_private.atribuicoes_acesso a
   join genesis_private.usuarios u on u.usuario_id=a.usuario_id
   where a.usuario_id=genesis_private.ator() and a.papel='united_gestao' and a.escopo='global'
     and a.inicio_em<=statement_timestamp() and a.revogado_em is null and u.pessoa_id is not null)
$$;

create function public.contexto_modo_sessao() returns jsonb
language sql stable security definer set search_path=''
as $$
 select jsonb_build_object('genesiano',genesis_private.modo_genesiano_ativo(),
   'alternavel',genesis_private.sessao_elegivel_para_modo() is not null)
$$;

create function public.alternar_modo_sessao(op uuid, genesiano boolean) returns jsonb
language plpgsql security definer set search_path=''
as $$
declare sessao uuid:=genesis_private.sessao_elegivel_para_modo(); cmd jsonb;
begin
 if sessao is null or genesiano is null then
   raise exception 'Alternância indisponível para esta sessão' using errcode='42501';
 end if;
 cmd:=jsonb_build_array(sessao,genesiano);
 if genesis_private.iniciar('alternar_modo_sessao',op,cmd) is not null then
   return public.contexto_modo_sessao();
 end if;
 if genesiano then
   insert into genesis_private.sessoes_modo_genesiano(sessao_id) values(sessao) on conflict do nothing;
 else
   delete from genesis_private.sessoes_modo_genesiano m where m.sessao_id=sessao;
 end if;
 perform genesis_private.auditar('alternar_modo_sessao',op,cmd,'sessao',sessao,null,null);
 return public.contexto_modo_sessao();
end;
$$;

revoke all on function genesis_private.modo_genesiano_ativo(),genesis_private.sessao_elegivel_para_modo() from public,anon,authenticated,service_role;
revoke all on function public.contexto_modo_sessao(),public.alternar_modo_sessao(uuid,boolean) from public,anon,authenticated,service_role;
grant execute on function public.contexto_modo_sessao(),public.alternar_modo_sessao(uuid,boolean) to authenticated;

CREATE OR REPLACE FUNCTION genesis_private.permite(acao text, alvo uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select not genesis_private.modo_genesiano_ativo()
 and exists (select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
   and (s.not_after is null or s.not_after>statement_timestamp()))
 and exists (
 select 1 from genesis_private.atribuicoes_acesso a
 where a.usuario_id=genesis_private.ator() and a.revogado_em is null
 and a.inicio_em <= statement_timestamp()
 and (alvo is null or exists(select 1 from public.campus c where c.campus_id=alvo and c.ativo))
 and ((acao='catalogo' and alvo is null) or a.escopo='global' or (alvo=a.campus_id and exists(select 1 from public.campus c where c.campus_id=a.campus_id and c.ativo)))
 and case acao
 when 'catalogo' then alvo is not null or a.escopo='global' or exists(select 1 from public.campus c where c.campus_id=a.campus_id and c.ativo)
 when 'ler' then a.papel in ('visualizador','operador','admin_campus','united_gestao','united_leitura')
 when 'escrever' then a.papel in ('operador','admin_campus','united_gestao')
 when 'gestao' then a.papel='united_gestao'
 when 'acessos' then a.papel='united_acessos'
 when 'auditar' then a.papel='auditor'
 else false end
 and (acao not in ('gestao','acessos','auditar') or (
 coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false) and exists (
 select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id'
 and s.user_id=auth.uid() and (s.not_after is null or s.not_after>statement_timestamp())
 )))
)
$function$;

create table genesis_private.gc_participacoes (
 participacao_id uuid primary key default gen_random_uuid(),
 gc_id uuid not null references genesis_private.gcs(gc_id),
 pessoa_id uuid not null references public.pessoas(pessoa_id),
 principal boolean not null,
 concordancia text not null check(char_length(btrim(concordancia)) between 1 and 500),
 registrada_por uuid not null references genesis_private.usuarios(usuario_id),
 iniciada_em timestamptz not null default statement_timestamp(),
 encerrada_em timestamptz,
 motivo_encerramento text
);
create unique index gc_participacao_aberta on genesis_private.gc_participacoes(gc_id,pessoa_id) where encerrada_em is null;
create unique index gc_referencia_principal on genesis_private.gc_participacoes(pessoa_id) where principal and encerrada_em is null;
alter table genesis_private.gc_participacoes enable row level security;
revoke all on genesis_private.gc_participacoes from public,anon,authenticated,service_role;

create function public.gc_participantes(campus_alvo uuid,grupo uuid) returns jsonb
language plpgsql stable security definer set search_path=''
as $$
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Participantes indisponíveis' using errcode='42501';
 end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',v.participacao_id,'nome',p.nome,'principal',v.principal) order by p.nome)
 from genesis_private.gc_participacoes v join public.pessoas p using(pessoa_id) join genesis_private.gcs g using(gc_id)
 where g.campus_id=campus_alvo and g.gc_id=grupo and v.encerrada_em is null
 and exists(select 1 from genesis_private.vinculos_pessoa_campus c where c.pessoa_id=v.pessoa_id and c.campus_id=g.campus_id
  and c.fim_em is null and c.inicio_em<=statement_timestamp())),'[]'::jsonb);
end;
$$;

create function public.gc_vincular(op uuid,campus_alvo uuid,grupo uuid,pessoa uuid,principal boolean,concordancia text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare registro uuid; cmd jsonb:=jsonb_build_array(campus_alvo,grupo,pessoa,principal,btrim(concordancia));
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Gestão de participantes indisponível' using errcode='42501';
 end if;
 registro:=genesis_private.iniciar('gc_vincular',op,cmd);
 if registro is not null then return registro; end if;
 if not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo and g.ativo)
  or not exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=pessoa
    and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
  or coalesce((select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h
    where h.pessoa_id=pessoa order by h.sequencia desc limit 1),'') not in ('genesiano','genesiano_membro') then
   raise exception 'GC ou Genesiano indisponível neste campus' using errcode='22023';
 end if;
 insert into genesis_private.gc_participacoes(gc_id,pessoa_id,principal,concordancia,registrada_por)
 values(grupo,pessoa,principal,btrim(concordancia),genesis_private.ator()) returning participacao_id into registro;
 perform genesis_private.auditar('gc_vincular',op,cmd,'gc_participacao',registro,campus_alvo,null);
 return registro;
end;
$$;

create function public.gc_encerrar_participacao(op uuid,campus_alvo uuid,alvo uuid,motivo text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare registro uuid; cmd jsonb:=jsonb_build_array(campus_alvo,alvo,btrim(motivo));
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Gestão de participantes indisponível' using errcode='42501';
 end if;
 if nullif(btrim(motivo),'') is null or char_length(motivo)>500 then
   raise exception 'Informe o motivo do encerramento' using errcode='22023';
 end if;
 registro:=genesis_private.iniciar('gc_encerrar_participacao',op,cmd);
 if registro is not null then return registro; end if;
 update genesis_private.gc_participacoes v set encerrada_em=statement_timestamp(),motivo_encerramento=btrim(motivo)
 from genesis_private.gcs g where v.participacao_id=alvo and v.gc_id=g.gc_id and g.campus_id=campus_alvo
   and v.encerrada_em is null returning v.participacao_id into registro;
 if not found then raise exception 'Participação indisponível' using errcode='22023'; end if;
 perform genesis_private.auditar('gc_encerrar_participacao',op,cmd,'gc_participacao',registro,campus_alvo,null);
 return registro;
end;
$$;

create function public.meus_gcs() returns jsonb
language sql stable security definer set search_path=''
as $$
 select coalesce(jsonb_agg(jsonb_build_object('nome',g.nome,'campus',c.nome,
 'dia',g.dia_semana,'horario',g.horario,'principal',v.principal) order by v.principal desc,g.nome),'[]'::jsonb)
 from genesis_private.gc_participacoes v join genesis_private.gcs g using(gc_id)
 join public.campus c using(campus_id)
 join genesis_private.usuarios u on u.pessoa_id=v.pessoa_id
 where u.usuario_id=genesis_private.ator() and v.encerrada_em is null and g.ativo and c.ativo
 and exists(select 1 from genesis_private.vinculos_pessoa_campus x where x.pessoa_id=v.pessoa_id and x.campus_id=g.campus_id
   and x.fim_em is null and x.inicio_em<=statement_timestamp())
$$;

revoke all on function public.gc_participantes(uuid,uuid),public.gc_vincular(uuid,uuid,uuid,uuid,boolean,text),
 public.gc_encerrar_participacao(uuid,uuid,uuid,text),public.meus_gcs() from public,anon,authenticated,service_role;
grant execute on function public.gc_participantes(uuid,uuid),public.gc_vincular(uuid,uuid,uuid,uuid,boolean,text),
 public.gc_encerrar_participacao(uuid,uuid,uuid,text),public.meus_gcs() to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,
 versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('modo-da-sessao','Usuários e Permissões','Alternância para experiência de Genesiano com restrição na sessão.','Usuários e Permissões','0.5.0-rc.7','0.5.0-rc.8','A designar',date '2026-12-02'),
 ('vinculo-gc','Gestão de GCs','Vínculos pessoais com concordância, referência principal e histórico.','Gestão de GCs','0.5.0-rc.7','0.5.0-rc.8','A designar',date '2026-12-02');

create table genesis_private.funcoes_ministeriais (
 funcao_id uuid primary key default gen_random_uuid(),
 componente_id uuid not null references public.componentes_institucionais(componente_id),
 nome text not null check(length(btrim(nome)) between 1 and 120),
 ativo boolean not null default true
);
create unique index funcoes_ministeriais_nome on genesis_private.funcoes_ministeriais(componente_id,lower(nome));

create table genesis_private.escala_necessidades (
 ocorrencia_id uuid not null,
 campus_id uuid not null references public.campus(campus_id),
 funcao_id uuid not null references genesis_private.funcoes_ministeriais(funcao_id),
 versao integer not null,
 vagas integer not null check (vagas between 0 and 1000),
 observacao text check (length(observacao)<=500),
 autor uuid not null references genesis_private.usuarios(usuario_id),
 registrado_em timestamptz not null default statement_timestamp(),
 primary key(ocorrencia_id,funcao_id,versao)
);
alter table genesis_private.funcoes_ministeriais enable row level security;
alter table genesis_private.escala_necessidades enable row level security;
revoke all on genesis_private.funcoes_ministeriais,genesis_private.escala_necessidades from public,anon,authenticated,service_role;

create function public.cadastrar_funcao_ministerial(op uuid,componente uuid,nome text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare registro uuid; cmd jsonb:=jsonb_build_array(componente,btrim(nome));
begin
 if not genesis_private.permite('gestao',null) then raise exception 'Catálogo restrito à United' using errcode='42501'; end if;
 perform genesis_private.exigir_totp_recente();
 registro:=genesis_private.iniciar('cadastrar_funcao_ministerial',op,cmd);
 if registro is not null then return registro; end if;
 insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(componente,btrim(nome)) returning funcao_id into registro;
 perform genesis_private.auditar('cadastrar_funcao_ministerial',op,cmd,'funcao_ministerial',registro,null,null);
 return registro;
end;
$$;

create function public.escala_planejamento(campus_alvo uuid,ocorrencia uuid,dia date) returns jsonb
language plpgsql stable security definer set search_path=''
as $$
declare item jsonb;
begin
 if not genesis_private.pode_gerir_agenda(campus_alvo) then raise exception 'Planejamento indisponível' using errcode='42501'; end if;
 item:=genesis_private.agenda_resolver(campus_alvo,ocorrencia,dia);
 if item is null or item->>'fonte' not in ('agenda','igrejas') then
   raise exception 'Ocorrência indisponível' using errcode='22023';
 end if;
 return jsonb_build_object('editavel',item->>'estado' not in ('cancelada','realizada'),
   'funcoes',coalesce((select jsonb_agg(jsonb_build_object('id',f.funcao_id,'nome',f.nome,'ministerio',m.nome) order by m.nome,f.nome)
     from genesis_private.funcoes_ministeriais f join public.componentes_institucionais m using(componente_id)
     join public.eixos e using(eixo_id) join public.campus c using(organizacao_id)
     where f.ativo and c.campus_id=campus_alvo),'[]'::jsonb),
   'necessidades',coalesce((select jsonb_agg(to_jsonb(n)) from (
     select distinct on(v.funcao_id) v.funcao_id,v.versao,v.vagas,v.observacao
     from genesis_private.escala_necessidades v where v.ocorrencia_id=ocorrencia and v.campus_id=campus_alvo
     order by v.funcao_id,v.versao desc
   ) n),'[]'::jsonb));
end;
$$;

create function public.escala_salvar_necessidade(op uuid,campus_alvo uuid,ocorrencia uuid,dia date,funcao uuid,
 versao_esperada integer,vagas integer,observacao text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare atual integer; registro uuid; escopo jsonb; cmd jsonb:=jsonb_build_array(campus_alvo,ocorrencia,dia,funcao,versao_esperada,vagas,btrim(observacao));
begin
 if not genesis_private.pode_gerir_agenda(campus_alvo) then raise exception 'Planejamento indisponível' using errcode='42501'; end if;
 registro:=genesis_private.iniciar('escala_salvar_necessidade',op,cmd);
 if registro is not null then return registro; end if;
 escopo:=public.escala_planejamento(campus_alvo,ocorrencia,dia);
 if not (escopo->>'editavel')::boolean or not exists(select 1 from jsonb_array_elements(escopo->'funcoes') x where (x->>'id')::uuid=funcao) then
   raise exception 'Ocorrência ou função indisponível' using errcode='22023';
 end if;
 select coalesce(max(n.versao),0) into atual from genesis_private.escala_necessidades n where n.ocorrencia_id=ocorrencia
   and n.campus_id=campus_alvo and n.funcao_id=funcao;
 if atual is distinct from versao_esperada then raise exception 'Atualize a consulta de vagas' using errcode='40001'; end if;
 insert into genesis_private.escala_necessidades(ocorrencia_id,campus_id,funcao_id,versao,vagas,observacao,autor)
 values(ocorrencia,campus_alvo,funcao,atual+1,vagas,nullif(btrim(observacao),''),genesis_private.ator());
 perform genesis_private.auditar('escala_salvar_necessidade',op,cmd,'agenda_ocorrencia',ocorrencia,campus_alvo,null);
 return ocorrencia;
end;
$$;
revoke all on function public.cadastrar_funcao_ministerial(uuid,uuid,text),public.escala_planejamento(uuid,uuid,date),
 public.escala_salvar_necessidade(uuid,uuid,uuid,date,uuid,integer,integer,text) from public,anon,authenticated,service_role;
grant execute on function public.cadastrar_funcao_ministerial(uuid,uuid,text),public.escala_planejamento(uuid,uuid,date),
 public.escala_salvar_necessidade(uuid,uuid,uuid,date,uuid,integer,integer,text) to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,
 versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values ('vagas-escala','Escalas de Serviço','Planejamento de necessidades por função e ocorrência.','Planejamento ministerial e Escalas','0.5.0-rc.7','0.5.0-rc.8','A designar',date '2026-12-02');

create table genesis_private.gc_encontros_registros (
 encontro_id uuid primary key,
 gc_id uuid not null references genesis_private.gcs(gc_id),
 dia date not null,
 tema text not null check(length(btrim(tema)) between 1 and 200),
 visitantes integer not null check(visitantes>=0),
 autor uuid not null references genesis_private.usuarios(usuario_id),
 registrado_em timestamptz not null default statement_timestamp()
);
alter table genesis_private.gc_encontros_registros enable row level security;
revoke all on genesis_private.gc_encontros_registros from public,anon,authenticated,service_role;

create function public.gc_registrar_encontro(op uuid,campus_alvo uuid,grupo uuid,dia date,tema text,visitantes integer)
returns uuid language plpgsql security definer set search_path=''
as $$
declare id uuid; anterior uuid; item jsonb; cmd jsonb:=jsonb_build_array(campus_alvo,grupo,dia,btrim(tema),visitantes);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Registro de encontro indisponível' using errcode='42501';
 end if;
 anterior:=genesis_private.iniciar('gc_registrar_encontro',op,cmd);
 if anterior is not null then return anterior; end if;
 if not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo) or dia is null then
   raise exception 'GC ou data indisponível' using errcode='22023';
 end if;
 id:=md5('gcs:'||grupo||':'||dia)::uuid;
 item:=genesis_private.agenda_resolver(campus_alvo,id,dia);
 if item is null or (item->>'inicio_utc')::timestamptz>statement_timestamp() or item->>'estado'='cancelada' then
   raise exception 'Escolha um encontro já iniciado e existente na Agenda' using errcode='22023';
 end if;
 insert into genesis_private.gc_encontros_registros(encontro_id,gc_id,dia,tema,visitantes,autor)
 values(id,grupo,dia,btrim(tema),visitantes,genesis_private.ator());
 perform genesis_private.auditar('gc_registrar_encontro',op,cmd,'agenda_ocorrencia',id,campus_alvo,null);
 return id;
end;
$$;

create function public.gc_acompanhamento(campus_alvo uuid,grupo uuid) returns jsonb
language sql stable security definer set search_path=''
as $$
 select jsonb_build_object('ultimo',max(e.dia),'encontros',count(e.encontro_id),'visitantes',coalesce(sum(e.visitantes),0),
   'revisar',g.ativo and coalesce(max(e.dia),g.criado_em::date) <= current_date-30)
 from genesis_private.gcs g left join genesis_private.gc_encontros_registros e using(gc_id)
 where g.gc_id=grupo and g.campus_id=campus_alvo and genesis_private.permite('gestao',campus_alvo)
 group by g.gc_id
$$;
revoke all on function public.gc_registrar_encontro(uuid,uuid,uuid,date,text,integer),public.gc_acompanhamento(uuid,uuid)
 from public,anon,authenticated,service_role;
grant execute on function public.gc_registrar_encontro(uuid,uuid,uuid,date,text,integer),public.gc_acompanhamento(uuid,uuid) to authenticated;

create table genesis_private.disponibilidade_ministerial (
 disponibilidade_id uuid primary key default gen_random_uuid(),
 pessoa_id uuid not null references public.pessoas(pessoa_id),
 campus_id uuid not null references public.campus(campus_id),
 tipo text not null check(tipo in ('habitual','indisponivel','preferencia')),
 dia smallint,
 hora_inicio time,
 hora_fim time,
 inicio timestamp,
 fim timestamp,
 frequencia integer,
 observacao text check(length(observacao)<=500),
 ativa boolean not null default true,
 check (
   (tipo='habitual' and dia between 0 and 6 and hora_inicio<hora_fim and inicio is null and fim is null and frequencia is null
    and dia is not null and hora_inicio is not null and hora_fim is not null)
   or (tipo='indisponivel' and inicio<fim and inicio is not null and fim is not null and dia is null and hora_inicio is null and hora_fim is null and frequencia is null)
   or (tipo='preferencia' and frequencia>=0 and frequencia is not null and dia is null and hora_inicio is null and hora_fim is null
    and inicio is null and fim is null)
 )
);
create unique index disponibilidade_preferencia on genesis_private.disponibilidade_ministerial(pessoa_id,campus_id)
 where ativa and tipo='preferencia';
alter table genesis_private.disponibilidade_ministerial enable row level security;
revoke all on genesis_private.disponibilidade_ministerial from public,anon,authenticated,service_role;
create function genesis_private.disponibilidade_titular(campus_alvo uuid) returns uuid
language sql stable security definer set search_path=''
as $$
 select u.pessoa_id from genesis_private.usuarios u
 where u.usuario_id=genesis_private.ator() and exists (
  select 1 from genesis_private.vinculos_pessoa_campus v join public.campus c using(campus_id)
  where v.pessoa_id=u.pessoa_id and c.ativo and v.campus_id=campus_alvo
    and v.fim_em is null and v.inicio_em<=statement_timestamp()
 )
$$;

create function public.minha_disponibilidade(campus_alvo uuid) returns jsonb
language sql stable security definer set search_path=''
as $$
 select coalesce(jsonb_agg(to_jsonb(d)-'pessoa_id'-'campus_id' order by d.tipo,d.dia,d.inicio),'[]'::jsonb)
 from genesis_private.disponibilidade_ministerial d
 where d.campus_id=campus_alvo and d.pessoa_id=genesis_private.disponibilidade_titular(campus_alvo) and d.ativa
$$;

create function public.salvar_disponibilidade(op uuid,campus_alvo uuid,alvo uuid,dados jsonb)
returns uuid language plpgsql security definer set search_path=''
as $$
declare pessoa uuid:=genesis_private.disponibilidade_titular(campus_alvo); registro uuid;
 categoria text:=dados->>'tipo'; cmd jsonb:=jsonb_build_array(campus_alvo,alvo,dados);
begin
 if pessoa is null then raise exception 'Disponibilidade indisponível neste campus' using errcode='42501'; end if;
 registro:=genesis_private.iniciar('salvar_disponibilidade',op,cmd);
 if registro is not null then return registro; end if;
 if alvo is not null then
   update genesis_private.disponibilidade_ministerial d set ativa=false
   where d.disponibilidade_id=alvo and d.campus_id=campus_alvo and d.pessoa_id=pessoa and d.ativa
   returning d.disponibilidade_id into registro;
   if not found then raise exception 'Disponibilidade indisponível' using errcode='22023'; end if;
 else
   if categoria='preferencia' then
     update genesis_private.disponibilidade_ministerial d set ativa=false
     where d.campus_id=campus_alvo and d.pessoa_id=pessoa and d.tipo='preferencia' and d.ativa;
   end if;
   insert into genesis_private.disponibilidade_ministerial(pessoa_id,campus_id,tipo,dia,hora_inicio,hora_fim,inicio,fim,frequencia,observacao)
   values(pessoa,campus_alvo,categoria,(dados->>'dia')::smallint,(dados->>'hora_inicio')::time,(dados->>'hora_fim')::time,
     (dados->>'inicio')::timestamp,(dados->>'fim')::timestamp,(dados->>'frequencia')::integer,nullif(btrim(dados->>'observacao'),''))
     returning disponibilidade_id into registro;
 end if;
 perform genesis_private.auditar('salvar_disponibilidade',op,cmd,'disponibilidade',registro,campus_alvo,null);
 return registro;
end;
$$;
revoke all on function genesis_private.disponibilidade_titular(uuid),public.minha_disponibilidade(uuid),public.salvar_disponibilidade(uuid,uuid,uuid,jsonb)
 from public,anon,authenticated,service_role;
grant execute on function public.minha_disponibilidade(uuid),public.salvar_disponibilidade(uuid,uuid,uuid,jsonb) to authenticated;

-- Origem: 20261202223735_gc_adendo06_rc9.sql
alter table genesis_private.gcs add column endereco_autorizado boolean not null default false;
create unique index gc_vinculo_formal_unico on genesis_private.gc_participacoes(pessoa_id) where encerrada_em is null;
alter table genesis_private.gcs add column capacidade_referencia integer not null default 16 check(capacidade_referencia>0),
 add column perfil text, add column data_inicio date;

create table genesis_private.gc_supervisoes (
 id uuid primary key default gen_random_uuid(), campus_id uuid not null references public.campus(campus_id),
 nome text not null check (length(btrim(nome)) between 1 and 120), pastor uuid not null references public.pessoas(pessoa_id),
 supervisor uuid not null references public.pessoas(pessoa_id), inicio timestamptz not null default now(), fim timestamptz,
 unique(id,campus_id)
);
create table genesis_private.gc_coordenacoes (
 id uuid primary key default gen_random_uuid(), campus_id uuid not null, supervisao uuid not null,
 nome text not null check (length(btrim(nome)) between 1 and 120), coordenador uuid not null references public.pessoas(pessoa_id),
 inicio timestamptz not null default now(), fim timestamptz, unique(id,campus_id),
 foreign key(supervisao,campus_id) references genesis_private.gc_supervisoes(id,campus_id)
);
create table genesis_private.gc_estrutura_grupos (
 id uuid primary key default gen_random_uuid(), gc_id uuid not null references genesis_private.gcs(gc_id),
 coordenacao uuid not null references genesis_private.gc_coordenacoes(id), inicio timestamptz not null default now(), fim timestamptz
);
create unique index gc_coordenacao_unica on genesis_private.gc_estrutura_grupos(gc_id) where fim is null;
create table genesis_private.gc_liderancas (
 id uuid primary key default gen_random_uuid(), gc_id uuid not null references genesis_private.gcs(gc_id),
 pessoa_id uuid not null references public.pessoas(pessoa_id), inicio timestamptz not null default now(), fim timestamptz
);
create unique index gc_lider_unico on genesis_private.gc_liderancas(gc_id,pessoa_id) where fim is null;

alter table genesis_private.gc_supervisoes enable row level security;
alter table genesis_private.gc_coordenacoes enable row level security;
alter table genesis_private.gc_estrutura_grupos enable row level security;
alter table genesis_private.gc_liderancas enable row level security;
revoke all on table genesis_private.gc_supervisoes,genesis_private.gc_coordenacoes,genesis_private.gc_estrutura_grupos,genesis_private.gc_liderancas from public,anon,authenticated,service_role;

create function genesis_private.gc_genesiano(pessoa uuid,campus_alvo uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from genesis_private.vinculos_pessoa_campus v join public.campus c using(campus_id)
  where c.ativo and v.pessoa_id=pessoa and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
 and coalesce((select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h
   where h.pessoa_id=pessoa order by h.sequencia desc limit 1),'') in ('genesiano','genesiano_membro')
$$;

-- Níveis específicos do módulo. Um modo de sessão restrito não conserva atribuições operacionais.
create function genesis_private.gc_competencia(grupo uuid) returns integer
language sql stable security definer set search_path='' as $$
 select coalesce((
  select case
   when genesis_private.permite('gestao',g.campus_id) then 5
   when exists(select 1 from genesis_private.liderancas_eixo l join public.eixos a using(eixo_id)
     join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
     where a.codigo='conexao' and l.pessoa_id=u.pessoa_id and v.campus_id=g.campus_id
     and v.pessoa_id=u.pessoa_id and v.fim_em is null and v.inicio_em<=statement_timestamp()
     and l.inicio_em<=statement_timestamp() and (l.fim_em is null or l.fim_em>statement_timestamp())) then 4
   when s.pastor=u.pessoa_id then 4 when s.supervisor=u.pessoa_id then 3 when c.coordenador=u.pessoa_id then 2
   when exists(select 1 from genesis_private.gc_liderancas l where l.gc_id=g.gc_id and l.pessoa_id=u.pessoa_id and l.fim is null) then 1
   else 0 end
  from genesis_private.gcs g
  join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
  left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
  left join genesis_private.gc_coordenacoes c on c.id=e.coordenacao and c.campus_id=g.campus_id and c.fim is null
  left join genesis_private.gc_supervisoes s on s.id=c.supervisao and s.campus_id=g.campus_id and s.fim is null
  where g.gc_id=grupo and not genesis_private.modo_genesiano_ativo()
   and exists(select 1 from auth.sessions a where a.id::text=auth.jwt()->>'session_id' and a.user_id=auth.uid()
     and (a.not_after is null or a.not_after>statement_timestamp()))
   and (genesis_private.permite('gestao',g.campus_id) or genesis_private.gc_genesiano(u.pessoa_id,g.campus_id))
 ),0)
$$;

create function public.gc_estrutura_salvar(op uuid,campus_alvo uuid,acao text,dados jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare id uuid; dono uuid:=(dados->>'pessoa')::uuid; pastor_id uuid:=(dados->>'pastor')::uuid;
 grupo uuid:=(dados->>'grupo')::uuid; pai uuid:=(dados->>'pai')::uuid; cmd jsonb:=jsonb_build_array(campus_alvo,acao,dados);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Organização de GCs indisponível' using errcode='42501';
 end if;
 perform genesis_private.exigir_totp_recente();
 id:=genesis_private.iniciar('gc_estrutura_salvar',op,cmd);
 if id is not null then return id; end if;
 if acao in ('supervisao','coordenacao','lider') and
   (not genesis_private.gc_genesiano(dono,campus_alvo) or not exists(select 1 from genesis_private.cadastro_pessoal p
     where p.pessoa_id=dono and p.nascimento<=current_date-interval '18 years')) then
   raise exception 'A pessoa precisa ter 18 anos e vínculo ativo neste campus' using errcode='22023';
 end if;
 if acao in ('grupo','lider','retirar_lider') and
    not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo) then
   raise exception 'GC indisponível neste campus' using errcode='22023';
 end if;
 case acao
 when 'supervisao' then
  if not genesis_private.gc_genesiano(pastor_id,campus_alvo) then raise exception 'Pastor sem vínculo no campus' using errcode='22023'; end if;
  insert into genesis_private.gc_supervisoes(campus_id,nome,pastor,supervisor)
  values(campus_alvo,btrim(dados->>'nome'),pastor_id,dono) returning gc_supervisoes.id into id;
 when 'coordenacao' then
  insert into genesis_private.gc_coordenacoes(campus_id,supervisao,nome,coordenador)
  select campus_alvo,s.id,btrim(dados->>'nome'),dono from genesis_private.gc_supervisoes s where s.id=pai and s.campus_id=campus_alvo and s.fim is null
  returning gc_coordenacoes.id into id;
 when 'grupo' then
  if not exists(select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes s on s.id=c.supervisao
    where c.id=pai and c.campus_id=campus_alvo and c.fim is null and s.fim is null) then
   raise exception 'Coordenação indisponível' using errcode='22023';
  end if;
  update genesis_private.gc_estrutura_grupos e set fim=statement_timestamp() where e.gc_id=grupo and e.fim is null;
  insert into genesis_private.gc_estrutura_grupos(gc_id,coordenacao) values(grupo,pai) returning gc_estrutura_grupos.id into id;
 when 'lider' then
  insert into genesis_private.gc_liderancas(gc_id,pessoa_id) values(grupo,dono) returning gc_liderancas.id into id;
 when 'retirar_lider' then
  update genesis_private.gc_liderancas l set fim=statement_timestamp()
   where l.gc_id=grupo and l.pessoa_id=dono and l.fim is null returning l.id into id;
 when 'encerrar_coordenacao' then
  if exists(select 1 from genesis_private.gc_estrutura_grupos e where e.coordenacao=pai and e.fim is null) then
    raise exception 'Transfira os GCs antes de encerrar a coordenação' using errcode='22023';
  end if;
  update genesis_private.gc_coordenacoes c set fim=statement_timestamp() where c.id=pai and c.campus_id=campus_alvo and c.fim is null returning c.id into id;
 when 'encerrar_supervisao' then
  if exists(select 1 from genesis_private.gc_coordenacoes c where c.supervisao=pai and c.fim is null) then
    raise exception 'Encerre as coordenações antes de encerrar a supervisão' using errcode='22023';
  end if;
  update genesis_private.gc_supervisoes s set fim=statement_timestamp() where s.id=pai and s.campus_id=campus_alvo and s.fim is null returning s.id into id;
 else raise exception 'Ação inválida' using errcode='22023';
 end case;
 if id is null then raise exception 'Atribuição indisponível' using errcode='22023'; end if;
 perform genesis_private.auditar('gc_estrutura_salvar',op,cmd,'estrutura_gc',id,campus_alvo,null);
 return id;
end;
$$;

create function public.gc_diretorio(campus_alvo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('nome',g.nome,'bairro',g.bairro,'endereco',case when g.endereco_autorizado then g.endereco end,
   'dia',g.dia_semana,'horario',g.horario) order by g.nome),'[]'::jsonb)
 from genesis_private.gcs g join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
 where g.campus_id=campus_alvo and g.ativo and genesis_private.gc_genesiano(u.pessoa_id,campus_alvo)
$$;

create function public.gc_estrutura(campus_alvo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object('admin',genesis_private.permite('gestao',campus_alvo),
   'supervisoes',coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'nome',s.nome,'pastor',p.nome,'supervisor',q.nome))
     from genesis_private.gc_supervisoes s join public.pessoas p on p.pessoa_id=s.pastor
     join public.pessoas q on q.pessoa_id=s.supervisor
     where s.campus_id=campus_alvo and s.fim is null and (genesis_private.permite('gestao',campus_alvo) or exists(
       select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_estrutura_grupos e on e.coordenacao=c.id
       where c.supervisao=s.id and c.fim is null and e.fim is null and genesis_private.gc_competencia(e.gc_id)>0))),'[]'::jsonb),
   'coordenacoes',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'nome',c.nome,'supervisao',c.supervisao,'coordenador',p.nome))
     from genesis_private.gc_coordenacoes c join public.pessoas p on p.pessoa_id=c.coordenador
     where c.campus_id=campus_alvo and c.fim is null and (genesis_private.permite('gestao',campus_alvo) or exists(
       select 1 from genesis_private.gc_estrutura_grupos e where e.coordenacao=c.id and e.fim is null and genesis_private.gc_competencia(e.gc_id)>0))),'[]'::jsonb),
   'grupos',coalesce((select jsonb_agg(jsonb_build_object('id',g.gc_id,'nome',g.nome,'ativo',g.ativo,'coordenacao',e.coordenacao,
     'perfil',g.perfil,'endereco_autorizado',g.endereco_autorizado,'data_inicio',g.data_inicio,'capacidade',g.capacidade_referencia,
     'competencia',genesis_private.gc_competencia(g.gc_id),'vinculados',(select count(*) from genesis_private.gc_participacoes v
       where v.gc_id=g.gc_id and v.encerrada_em is null and genesis_private.gc_genesiano(v.pessoa_id,g.campus_id)),
     'lideres',coalesce((select jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome))
       from genesis_private.gc_liderancas l join public.pessoas p using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null),'[]'::jsonb))
     order by g.nome) from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
     where g.campus_id=campus_alvo and genesis_private.gc_competencia(g.gc_id)>0),'[]'::jsonb))
$$;


create function public.gc_perfil_salvar(op uuid,grupo uuid,perfil_novo text,inicio date,divulgar_endereco boolean)
returns uuid language plpgsql security definer set search_path='' as $$
declare campus uuid; id uuid; cmd jsonb:=jsonb_build_array(grupo,btrim(perfil_novo),inicio,divulgar_endereco);
begin
 if genesis_private.gc_competencia(grupo)<5 then raise exception 'Cadastro indisponível' using errcode='42501'; end if;
 if length(perfil_novo)>120 or divulgar_endereco is null then raise exception 'Dados do GC inválidos' using errcode='22023'; end if;
 id:=genesis_private.iniciar('gc_perfil_salvar',op,cmd);
 if id is not null then return id; end if;
 update genesis_private.gcs g set perfil=nullif(btrim(perfil_novo),''),data_inicio=inicio,endereco_autorizado=divulgar_endereco
 where g.gc_id=grupo returning g.campus_id into campus;
 perform genesis_private.auditar('gc_perfil_salvar',op,cmd,'gc',grupo,campus,null);
 return grupo;
end;
$$;

create table genesis_private.gc_programacoes (
 id uuid primary key default gen_random_uuid(), gc_id uuid not null references genesis_private.gcs(gc_id),
 dia smallint not null, hora time not null, ativo boolean not null, inicio timestamptz not null, fim timestamptz
);
create unique index gc_programacao_vigente on genesis_private.gc_programacoes(gc_id) where fim is null;
alter table genesis_private.gc_programacoes enable row level security;
revoke all on table genesis_private.gc_programacoes from public,anon,authenticated,service_role;
insert into genesis_private.gc_programacoes(gc_id,dia,hora,ativo,inicio)
 select gc_id,dia_semana,horario,ativo,criado_em from genesis_private.gcs;

create function genesis_private.gc_versionar_programacao() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if tg_op='UPDATE' and row(old.dia_semana,old.horario,old.ativo) is not distinct from row(new.dia_semana,new.horario,new.ativo) then return new; end if;
 if tg_op='UPDATE' then
  update genesis_private.gc_programacoes p set fim=statement_timestamp() where p.gc_id=new.gc_id and p.fim is null;
 end if;
 insert into genesis_private.gc_programacoes(gc_id,dia,hora,ativo,inicio)
 values(new.gc_id,new.dia_semana,new.horario,new.ativo,case when tg_op='INSERT' then new.criado_em else statement_timestamp() end);
 return new;
end;
$$;
create trigger versionar_programacao after insert or update on genesis_private.gcs
 for each row execute function genesis_private.gc_versionar_programacao();

alter table genesis_private.gc_encontros_registros add column situacao text not null default 'realizado'
 check(situacao in ('realizado','nao_realizado','reagendado')),
 add column motivo text, add column novo_horario timestamp,
 alter column tema drop not null;
alter table genesis_private.gc_encontros_registros add constraint gc_resultado_coerente check(
 (situacao='realizado' and tema is not null) or
 (situacao='nao_realizado' and nullif(btrim(motivo),'') is not null and visitantes=0) or
 (situacao='reagendado' and novo_horario is not null and visitantes=0)
);
create table genesis_private.gc_frequencias (
 encontro_id uuid not null references genesis_private.gc_encontros_registros(encontro_id),
 pessoa_id uuid not null references public.pessoas(pessoa_id),
 situacao text not null check(situacao in ('presente','ausente','justificada','visitante')),
 autor uuid not null references genesis_private.usuarios(usuario_id), atualizada_em timestamptz not null default now(),
 primary key(encontro_id,pessoa_id)
);
alter table genesis_private.gc_frequencias enable row level security;
revoke all on table genesis_private.gc_frequencias from public,anon,authenticated,service_role;

create function genesis_private.gc_slots(grupo uuid,de date,ate date)
returns table(id uuid,dia date,inicio timestamp,inicio_utc timestamptz,situacao text,tema text,visitantes integer,motivo text,novo_horario timestamp)
language sql stable security definer set search_path='' as $$
 with previstos as (
   select distinct on (d.data) d.data dia,d.data+p.hora inicio_local
   from genesis_private.gcs g join public.campus c using(campus_id)
   join genesis_private.gc_programacoes p on p.gc_id=g.gc_id
   cross join lateral (select n::date data from generate_series(de::timestamp,ate::timestamp,'1 day') n) d
   where g.gc_id=grupo and p.ativo and p.dia=extract(dow from d.data) and ate-de between 0 and 93
   and ((d.data+p.hora) at time zone c.fuso_iana)>=p.inicio
   and (p.fim is null or ((d.data+p.hora) at time zone c.fuso_iana)<p.fim)
   order by d.data,p.inicio desc
 ), base as (
   select p.dia,p.inicio_local from previstos p
   union all
   select e.dia,e.dia + g.horario from genesis_private.gc_encontros_registros e
   join genesis_private.gcs g using(gc_id) where e.gc_id=grupo and e.dia between de and ate
   and not exists(select 1 from previstos p where p.dia=e.dia)
 )
 select md5('gcs:'||grupo||':'||b.dia)::uuid,b.dia,b.inicio_local,
   coalesce(e.novo_horario,b.inicio_local) at time zone c.fuso_iana,
   coalesce(e.situacao,case when (b.inicio_local at time zone c.fuso_iana)<statement_timestamp() then 'sem_registro' else 'previsto' end),
   e.tema,e.visitantes,e.motivo,e.novo_horario
 from base b join genesis_private.gcs g on g.gc_id=grupo join public.campus c using(campus_id)
 left join genesis_private.gc_encontros_registros e on e.gc_id=grupo and e.encontro_id=md5('gcs:'||grupo||':'||b.dia)::uuid
 order by b.dia
$$;

create function public.gc_encontros(grupo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Encontros indisponíveis' using errcode='42501'; end if;
 if de is null or ate is null or ate-de not between 0 and 93 then raise exception 'Período inválido' using errcode='22023'; end if;
 return coalesce((select jsonb_agg(to_jsonb(x)) from genesis_private.gc_slots(grupo,de,ate) x),'[]'::jsonb);
end;
$$;

create function public.gc_resultado_salvar(op uuid,grupo uuid,dia date,estado text,dados jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare registro uuid; x record; campus uuid; fuso text; novo timestamp; cmd jsonb:=jsonb_build_array(grupo,dia,estado,dados);
begin
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Registro indisponível' using errcode='42501'; end if;
 registro:=genesis_private.iniciar('gc_resultado_salvar',op,cmd);
 if registro is not null then return registro; end if;
 perform 1 from genesis_private.gcs g where g.gc_id=grupo for update;
 select * into x from genesis_private.gc_slots(grupo,dia,dia);
 if not found or estado is null or estado not in ('realizado','nao_realizado','reagendado') or
   x.situacao in ('realizado','nao_realizado') or (estado<>'reagendado' and x.inicio_utc>statement_timestamp()) then
   raise exception 'Encontro indisponível para esta operação' using errcode='22023';
 end if;
 select g.campus_id,c.fuso_iana into strict campus,fuso from genesis_private.gcs g join public.campus c using(campus_id) where g.gc_id=grupo;
 novo:=(dados->>'novo_horario')::timestamp;
 if estado='reagendado' and (novo is null or (novo at time zone fuso)<=statement_timestamp()
   or ((novo at time zone fuso) at time zone fuso)<>novo) then
   raise exception 'Informe um novo horário futuro no fuso do campus' using errcode='22023';
 end if;
 insert into genesis_private.gc_encontros_registros(encontro_id,gc_id,dia,tema,visitantes,autor,situacao,motivo,novo_horario)
 values(x.id,grupo,dia,case when estado='realizado' then nullif(btrim(dados->>'tema'),'') end,
   case when estado='realizado' then coalesce((dados->>'visitantes')::int,0) else 0 end,
   genesis_private.ator(),estado,nullif(btrim(dados->>'motivo'),''),case when estado='reagendado' then novo else x.novo_horario end)
 on conflict(encontro_id) do update set situacao=excluded.situacao,tema=excluded.tema,visitantes=excluded.visitantes,
 motivo=excluded.motivo,novo_horario=excluded.novo_horario,autor=excluded.autor;
 perform genesis_private.auditar('gc_resultado_salvar',op,cmd,'encontro_gc',x.id,campus,null);
 return x.id;
end;
$$;

create or replace function public.gc_registrar_encontro(op uuid,campus_alvo uuid,grupo uuid,dia date,tema text,visitantes integer)
returns uuid language plpgsql security definer set search_path=''
as $$
begin
 if not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo) then
   raise exception 'GC indisponível' using errcode='42501';
 end if;
 return public.gc_resultado_salvar(op,grupo,dia,'realizado',jsonb_build_object('tema',tema,'visitantes',visitantes));
end;
$$;

create function public.gc_frequencia_salvar(op uuid,encontro uuid,pessoa uuid,estado text)
returns uuid language plpgsql security definer set search_path='' as $$
declare grupo uuid; campus uuid; dia_encontro date; id uuid; cmd jsonb:=jsonb_build_array(encontro,pessoa,estado);
begin
 select e.gc_id,g.campus_id,e.dia into grupo,campus,dia_encontro from genesis_private.gc_encontros_registros e
 join genesis_private.gcs g using(gc_id) where e.encontro_id=encontro and e.situacao='realizado';
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Frequência indisponível' using errcode='42501'; end if;
 id:=genesis_private.iniciar('gc_frequencia_salvar',op,cmd); if id is not null then return id; end if;
 if not genesis_private.gc_genesiano(pessoa,campus) or estado is null or estado not in ('presente','ausente','justificada','visitante')
  or ((estado<>'visitante') <> exists(select 1 from genesis_private.gc_participacoes v where v.gc_id=grupo and v.pessoa_id=pessoa
     and v.iniciada_em::date<=dia_encontro and (v.encerrada_em is null or v.encerrada_em::date>=dia_encontro))) then
   raise exception 'A frequência precisa corresponder ao vínculo ou à condição de visitante' using errcode='22023';
 end if;
 insert into genesis_private.gc_frequencias(encontro_id,pessoa_id,situacao,autor)
 values(encontro,pessoa,estado,genesis_private.ator())
 on conflict(encontro_id,pessoa_id) do update set situacao=excluded.situacao,autor=excluded.autor,atualizada_em=statement_timestamp();
 perform genesis_private.auditar('gc_frequencia_salvar',op,cmd,'encontro_gc',encontro,campus,null);
 return encontro;
end;
$$;

create function public.gc_frequencia(encontro uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('pessoa',p.pessoa_id,'nome',p.nome,'situacao',f.situacao) order by p.nome),'[]'::jsonb)
 from genesis_private.gc_frequencias f join public.pessoas p using(pessoa_id)
 join genesis_private.gc_encontros_registros e using(encontro_id)
 where f.encontro_id=encontro and genesis_private.gc_competencia(e.gc_id)>0
$$;

create function public.gc_participantes_escopo(grupo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',v.participacao_id,'pessoa',p.pessoa_id,'nome',p.nome) order by p.nome),'[]'::jsonb)
 from genesis_private.gc_participacoes v join public.pessoas p using(pessoa_id)
 join genesis_private.gcs g using(gc_id)
 where g.gc_id=grupo and genesis_private.gc_competencia(grupo)>0 and v.encerrada_em is null
  and genesis_private.gc_genesiano(v.pessoa_id,g.campus_id)
$$;

create function public.gc_pendencias(campus_alvo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if de is null or ate is null or ate-de not between 0 and 93 then raise exception 'Período inválido' using errcode='22023'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',g.gc_id,'nome',g.nome,'coordenacao',e.coordenacao,
   'lideres',coalesce((select string_agg(p.nome,', ' order by p.nome) from genesis_private.gc_liderancas l
    join public.pessoas p using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null),''),
   'previstos',x.previstos,'realizados',x.realizados,'nao_realizados',x.nao_realizados,'sem_registro',x.sem_registro,
   'reagendados',x.reagendados,'visitantes',x.visitantes,
   'prolongado',g.ativo and coalesce((select max(r.dia) from genesis_private.gc_encontros_registros r where r.gc_id=g.gc_id and r.situacao='realizado'),g.criado_em::date)<=current_date-30)
   order by g.nome)
  from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
  cross join lateral (select count(*) previstos,count(*) filter(where s.situacao='realizado') realizados,
    count(*) filter(where s.situacao='nao_realizado') nao_realizados,
    count(*) filter(where s.situacao='sem_registro' or (s.situacao='reagendado' and s.inicio_utc<statement_timestamp())) sem_registro,
    count(*) filter(where s.situacao='reagendado') reagendados,
    coalesce(sum(s.visitantes) filter(where s.situacao='realizado'),0) visitantes
    from genesis_private.gc_slots(g.gc_id,de,ate) s) x
  where g.campus_id=campus_alvo and genesis_private.gc_competencia(g.gc_id)>0),'[]'::jsonb);
end;
$$;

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


create table genesis_private.gc_multiplicacoes (
 id uuid primary key default gen_random_uuid(), origem uuid not null references genesis_private.gcs(gc_id),
 dados jsonb not null, autor uuid not null references genesis_private.usuarios(usuario_id),
 situacao text not null check(situacao in ('planejada','efetivada')),
 criada_em timestamptz not null default statement_timestamp(), efetivada_em timestamptz,
 efetivada_por uuid references genesis_private.usuarios(usuario_id)
);
create table genesis_private.gc_origens (
 destino uuid primary key references genesis_private.gcs(gc_id), origem uuid not null references genesis_private.gcs(gc_id),
 multiplicacao uuid not null references genesis_private.gc_multiplicacoes(id), check(destino<>origem)
);
create table genesis_private.gc_notificacoes (
 multiplicacao uuid not null references genesis_private.gc_multiplicacoes(id), pessoa_id uuid not null references public.pessoas(pessoa_id),
 origem uuid not null references genesis_private.gcs(gc_id), destino uuid not null references genesis_private.gcs(gc_id),
 criada_em timestamptz not null default statement_timestamp(), lida_em timestamptz, primary key(multiplicacao,pessoa_id)
);
alter table genesis_private.gc_multiplicacoes enable row level security;
alter table genesis_private.gc_origens enable row level security;
alter table genesis_private.gc_notificacoes enable row level security;
revoke all on table genesis_private.gc_multiplicacoes,genesis_private.gc_origens,genesis_private.gc_notificacoes from public,anon,authenticated,service_role;

create function public.gc_multiplicacao_planejar(op uuid,grupo uuid,distribuicao jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare id uuid; campus uuid; cmd jsonb:=jsonb_build_array(grupo,distribuicao);
begin
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Planejamento indisponível' using errcode='42501'; end if;
 if jsonb_typeof(distribuicao) is distinct from 'array' or jsonb_array_length(distribuicao) not between 1 and 500 then
  raise exception 'Informe a distribuição proposta' using errcode='22023';
 end if;
 id:=genesis_private.iniciar('gc_multiplicacao_planejar',op,cmd); if id is not null then return id; end if;
 select g.campus_id into strict campus from genesis_private.gcs g where g.gc_id=grupo;
 insert into genesis_private.gc_multiplicacoes(origem,dados,autor,situacao) values(grupo,distribuicao,genesis_private.ator(),'planejada')
 returning gc_multiplicacoes.id into id;
 perform genesis_private.auditar('gc_multiplicacao_planejar',op,cmd,'multiplicacao_gc',id,campus,null);
 return id;
end;
$$;

create function public.gc_multiplicacao_efetivar(op uuid,plano uuid)
returns uuid language plpgsql security definer set search_path='' as $$
declare m genesis_private.gc_multiplicacoes%rowtype; mov jsonb; origem_v genesis_private.gc_participacoes%rowtype;
 alvo uuid; campus uuid; id uuid; cmd jsonb:=jsonb_build_array(plano);
begin
 select * into m from genesis_private.gc_multiplicacoes p where p.id=plano;
 if genesis_private.gc_competencia(m.origem)<2 then raise exception 'Efetivação indisponível' using errcode='42501'; end if;
 id:=genesis_private.iniciar('gc_multiplicacao_efetivar',op,cmd); if id is not null then return id; end if;
 select * into m from genesis_private.gc_multiplicacoes p where p.id=plano for update;
 if m.situacao<>'planejada' then raise exception 'Plano já efetivado' using errcode='22023'; end if;
 select g.campus_id into strict campus from genesis_private.gcs g where g.gc_id=m.origem;
 perform 1 from public.campus c where c.campus_id=campus for update;
 if (select count(distinct x->>'participacao') from jsonb_array_elements(m.dados) x)<>jsonb_array_length(m.dados) then
   raise exception 'Há participações repetidas ou inválidas no plano' using errcode='22023';
 end if;
 for mov in select value from jsonb_array_elements(m.dados) loop
   alvo:=(mov->>'destino')::uuid;
   select * into origem_v from genesis_private.gc_participacoes v
    where v.participacao_id=(mov->>'participacao')::uuid and v.gc_id=m.origem and v.encerrada_em is null for update;
   if not found or not genesis_private.gc_genesiano(origem_v.pessoa_id,campus) or alvo=m.origem
     or not exists(select 1 from genesis_private.gcs g where g.gc_id=alvo and g.campus_id=campus and g.ativo)
     or genesis_private.gc_competencia(alvo)<2
     or exists(select 1 from genesis_private.gc_origens o where o.destino=alvo and o.origem<>m.origem)
     or exists(with recursive ancestrais(gc) as (
        select m.origem union select z.origem from genesis_private.gc_origens z join ancestrais a on a.gc=z.destino
      ) select 1 from ancestrais where gc=alvo) then
     raise exception 'Participante ou destino fora da distribuição autorizada' using errcode='22023';
   end if;
   insert into genesis_private.gc_origens(destino,origem,multiplicacao) values(alvo,m.origem,plano) on conflict(destino) do nothing;
   update genesis_private.gc_participacoes v set encerrada_em=statement_timestamp(),motivo_encerramento='Multiplicação aprovada'
    where v.participacao_id=origem_v.participacao_id;
   insert into genesis_private.gc_participacoes(gc_id,pessoa_id,principal,concordancia,registrada_por)
   values(alvo,origem_v.pessoa_id,true,'Transferência por multiplicação institucional '||plano,genesis_private.ator());
   insert into genesis_private.gc_notificacoes(multiplicacao,pessoa_id,origem,destino)
   values(plano,origem_v.pessoa_id,m.origem,alvo);
 end loop;
 update genesis_private.gc_multiplicacoes p set situacao='efetivada',efetivada_em=statement_timestamp(),efetivada_por=genesis_private.ator() where p.id=plano;
 perform genesis_private.auditar('gc_multiplicacao_efetivar',op,cmd,'multiplicacao_gc',plano,campus,null);
 return plano;
end;
$$;

create function public.gc_multiplicacoes(grupo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'situacao',m.situacao,'data',m.criada_em,'quantidade',jsonb_array_length(m.dados))
   order by m.criada_em desc),'[]'::jsonb)
 from genesis_private.gc_multiplicacoes m where m.origem=grupo and genesis_private.gc_competencia(grupo)>0
$$;
create function public.gc_meus_avisos() returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',n.multiplicacao,'origem',a.nome,'destino',b.nome,'data',n.criada_em)
  order by n.criada_em desc),'[]'::jsonb)
 from genesis_private.gc_notificacoes n join genesis_private.gcs a on a.gc_id=n.origem join genesis_private.gcs b on b.gc_id=n.destino
 join genesis_private.usuarios u on u.pessoa_id=n.pessoa_id where u.usuario_id=genesis_private.ator()
   and n.lida_em is null and genesis_private.gc_genesiano(u.pessoa_id,b.campus_id)
$$;
create function public.gc_marcar_aviso(plano uuid) returns void
language sql security definer set search_path='' as $$
 update genesis_private.gc_notificacoes n set lida_em=statement_timestamp() from genesis_private.usuarios u
 where n.multiplicacao=plano and n.pessoa_id=u.pessoa_id and u.usuario_id=genesis_private.ator() and n.lida_em is null
$$;

do $grants$
declare f record;
begin
 for f in select n.nspname as esquema,p.proname,p.oid from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where (n.nspname='genesis_private' and p.proname in ('gc_genesiano','gc_competencia','gc_versionar_programacao','gc_slots'))
   or (n.nspname='public' and p.proname in ('gc_estrutura_salvar','gc_diretorio','gc_estrutura','gc_perfil_salvar','gc_encontros',
    'gc_resultado_salvar','gc_frequencia_salvar','gc_frequencia','gc_participantes_escopo','gc_pendencias',
    'gc_multiplicacao_planejar','gc_multiplicacao_efetivar','gc_multiplicacoes','gc_meus_avisos','gc_marcar_aviso'))
 loop
  execute format('revoke all on function %I.%I(%s) from public,anon,authenticated,service_role',f.esquema,f.proname,pg_get_function_identity_arguments(f.oid));
  if f.esquema='public' then
   execute format('grant execute on function %I.%I(%s) to authenticated',f.esquema,f.proname,pg_get_function_identity_arguments(f.oid));
  end if;
 end loop;
end;
$grants$;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,
 versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('gc-hierarquia','Gestão de GCs','Supervisões, coordenações, grupos e lideranças compartilhadas com escopo por atribuição.','Estrutura e competências de GCs','0.5.0-rc.8','0.5.0-rc.9','A designar',date '2026-12-02'),
 ('vinculo-gc','Gestão de GCs','Vínculo único, visitas e transferência por multiplicação aprovada com aviso ao participante.','Fluxos de vinculação e multiplicação','0.5.0-rc.8','0.5.0-rc.9','A designar',date '2026-12-02'),
 ('agenda-gc','Agenda institucional','Programação semanal e frequência consultadas exclusivamente na área dos GCs.','Fluxo de encontros e pendências','0.5.0-rc.8','0.5.0-rc.9','A designar',date '2026-12-02');

create table genesis_private.gc_resultados_historico (
 id uuid primary key default gen_random_uuid(), encontro uuid not null references genesis_private.gc_encontros_registros(encontro_id),
 anterior jsonb not null, alterado_em timestamptz not null default statement_timestamp()
);
alter table genesis_private.gc_resultados_historico enable row level security;
revoke all on table genesis_private.gc_resultados_historico from public,anon,authenticated,service_role;
create function genesis_private.gc_guardar_resultado() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 insert into genesis_private.gc_resultados_historico(encontro,anterior) values(old.encontro_id,to_jsonb(old));
 return new;
end;
$$;
revoke all on function genesis_private.gc_guardar_resultado() from public,anon,authenticated,service_role;
create trigger gc_guardar_resultado before update on genesis_private.gc_encontros_registros for each row execute function genesis_private.gc_guardar_resultado();

create function public.gc_multiplicacao_detalhar(plano uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare m genesis_private.gc_multiplicacoes%rowtype; resultado jsonb;
begin
 select * into m from genesis_private.gc_multiplicacoes a where a.id=plano;
 if genesis_private.gc_competencia(m.origem)<2 then raise exception 'Plano indisponível' using errcode='42501'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('nome',p.nome,'destino',d.nome) order by p.nome),'[]'::jsonb)
 into resultado from jsonb_array_elements(m.dados) x
 join genesis_private.gc_participacoes v on v.participacao_id=(x->>'participacao')::uuid and v.gc_id=m.origem
 join public.pessoas p on p.pessoa_id=v.pessoa_id
 join genesis_private.gcs d on d.gc_id=(x->>'destino')::uuid and genesis_private.gc_competencia(d.gc_id)>=2;
 if jsonb_array_length(resultado)<>jsonb_array_length(m.dados) then
   raise exception 'A distribuição contém um destino fora da sua competência ou um vínculo inválido' using errcode='42501';
 end if;
 return resultado;
end;
$$;

create function public.gc_mapa_estrutura(campus_alvo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('gc',g.nome,'coordenacao',c.nome,'supervisao',s.nome,
   'pastor',p.nome,'coordenador',q.nome,'supervisor',r.nome,'lideres',(select string_agg(lp.nome,', ' order by lp.nome)
    from genesis_private.gc_liderancas l join public.pessoas lp using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null)) order by g.nome),'[]'::jsonb)
 from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
 left join genesis_private.gc_coordenacoes c on c.id=e.coordenacao and c.campus_id=g.campus_id and c.fim is null
 left join genesis_private.gc_supervisoes s on s.id=c.supervisao and s.fim is null
 left join public.pessoas p on p.pessoa_id=s.pastor
 left join public.pessoas q on q.pessoa_id=c.coordenador
 left join public.pessoas r on r.pessoa_id=s.supervisor
 where g.campus_id=campus_alvo and g.ativo and genesis_private.pode_consultar_mapa(campus_alvo)
$$;

create function public.gc_buscar_visitante(grupo uuid,nome_completo text) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome)),'[]'::jsonb)
 from public.pessoas p join genesis_private.gcs g on g.gc_id=grupo
 where genesis_private.gc_competencia(grupo)>0 and length(btrim(nome_completo)) between 4 and 200
 and lower(p.nome)=lower(btrim(nome_completo)) and genesis_private.gc_genesiano(p.pessoa_id,g.campus_id)
$$;

revoke all on function public.gc_multiplicacao_detalhar(uuid),public.gc_mapa_estrutura(uuid),public.gc_buscar_visitante(uuid,text)
 from public,anon,authenticated,service_role;
grant execute on function public.gc_multiplicacao_detalhar(uuid),public.gc_mapa_estrutura(uuid),public.gc_buscar_visitante(uuid,text) to authenticated;

create or replace function public.gc_vincular(op uuid,campus_alvo uuid,grupo uuid,pessoa uuid,principal boolean,concordancia text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare registro uuid; cmd jsonb:=jsonb_build_array(campus_alvo,grupo,pessoa,principal,btrim(concordancia));
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Gestão de participantes indisponível' using errcode='42501';
 end if;
 registro:=genesis_private.iniciar('gc_vincular',op,cmd);
 if registro is not null then return registro; end if;
 if principal is distinct from true then
   raise exception 'Visitas são registradas na frequência do encontro. O vínculo formal é único.' using errcode='22023';
 end if;
 if not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo and g.ativo)
  or not exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=pessoa
    and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
  or coalesce((select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h
    where h.pessoa_id=pessoa order by h.sequencia desc limit 1),'') not in ('genesiano','genesiano_membro') then
   raise exception 'GC ou Genesiano indisponível neste campus' using errcode='22023';
 end if;
 insert into genesis_private.gc_participacoes(gc_id,pessoa_id,principal,concordancia,registrada_por)
 values(grupo,pessoa,principal,btrim(concordancia),genesis_private.ator()) returning participacao_id into registro;
 perform genesis_private.auditar('gc_vincular',op,cmd,'gc_participacao',registro,campus_alvo,null);
 return registro;
end;
$$;

-- Origem: 20261202231127_modo_e_acompanhamento_gc_rc10.sql
create function public.contexto_sessao_aplicacao() returns jsonb
language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('pessoas',public.contexto_pessoas(),'ficha',public.contexto_ficha_pessoas(),
   'campus_mapa',public.campus_mapa_institucional(),'modo',public.contexto_modo_sessao())
$$;
revoke all on function public.contexto_sessao_aplicacao() from public,anon,authenticated,service_role;
grant execute on function public.contexto_sessao_aplicacao() to authenticated;
create table genesis_private.gc_cobrancas (
 id uuid primary key default gen_random_uuid(),
 gc_id uuid not null references genesis_private.gcs(gc_id),
 dia date not null,
 autor uuid not null references genesis_private.usuarios(usuario_id),
 mensagem text check (mensagem is null or length(mensagem) between 1 and 500),
 criada_em timestamptz not null default statement_timestamp()
);
create index gc_cobrancas_encontro on genesis_private.gc_cobrancas(gc_id,dia,criada_em desc);
alter table genesis_private.gc_cobrancas enable row level security;
revoke all on genesis_private.gc_cobrancas from public,anon,authenticated,service_role;

create function public.gc_cobrar_encontro(op uuid,grupo uuid,dia_previsto date,mensagem text) returns uuid
language plpgsql security definer set search_path='' as $$
declare id uuid; campus uuid; comando jsonb:=jsonb_build_array(grupo,dia_previsto,nullif(btrim(mensagem),''));
begin
 if genesis_private.gc_competencia(grupo)<2 then
   raise exception 'Cobrança indisponível para este grupo' using errcode='42501';
 end if;
 id:=genesis_private.iniciar('gc_cobrar_encontro',op,comando);
 if id is not null then return id; end if;
 select g.campus_id into strict campus from genesis_private.gcs g where g.gc_id=grupo for update;
 if not exists(select 1 from genesis_private.gc_slots(grupo,dia_previsto,dia_previsto) s
   where s.inicio_utc<=statement_timestamp() and s.situacao in ('sem_registro','reagendado')) then
   raise exception 'O encontro não tem lançamento pendente' using errcode='22023';
 end if;
 insert into genesis_private.gc_cobrancas(gc_id,dia,autor,mensagem)
 values(grupo,dia_previsto,genesis_private.ator(),nullif(btrim(mensagem),'')) returning gc_cobrancas.id into id;
 perform genesis_private.auditar('gc_cobrar_encontro',op,comando,'gc_cobranca',id,campus,null);
 return id;
end;
$$;

create function public.gc_historico_cobrancas(grupo uuid,de date,ate date) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('dia',c.dia,'data',c.criada_em,'mensagem',c.mensagem,'autor',p.nome)
   order by c.criada_em desc),'[]'::jsonb)
 from genesis_private.gc_cobrancas c
 join genesis_private.usuarios u on u.usuario_id=c.autor
 left join public.pessoas p on p.pessoa_id=u.pessoa_id
 where genesis_private.gc_competencia(grupo)>0 and c.gc_id=grupo and ate-de between 0 and 93 and c.dia between de and ate
$$;

create function public.gc_meus_lembretes() returns jsonb
language sql stable security definer set search_path='' as $$
 with lideranca as (
   select g.gc_id,g.nome,g.campus_id,l.inicio,
     (statement_timestamp() at time zone c.fuso_iana)::date hoje,
     (l.inicio at time zone c.fuso_iana)::date inicio_local
   from genesis_private.usuarios u join genesis_private.gc_liderancas l using(pessoa_id)
   join genesis_private.gcs g using(gc_id) join public.campus c using(campus_id)
   where u.usuario_id=genesis_private.ator() and l.fim is null and l.inicio<=statement_timestamp()
   and genesis_private.gc_competencia(g.gc_id)>0
 ), pendencias as (
   select l.nome,l.campus_id,x.dia,x.inicio_utc,x.id,l.gc_id,
     (select jsonb_build_object('data',c.criada_em,'mensagem',c.mensagem)
      from genesis_private.gc_cobrancas c where c.gc_id=l.gc_id and c.dia=x.dia
      order by c.criada_em desc,c.id desc limit 1) cobranca
   from lideranca l
   cross join lateral generate_series(0,greatest(0,(l.hoje-l.inicio_local)/90)) periodos(n)
   cross join lateral genesis_private.gc_slots(l.gc_id,l.inicio_local+90*periodos.n,
     least(l.hoje,l.inicio_local+90*periodos.n+89)) x
   where x.situacao in ('sem_registro','reagendado') and x.inicio_utc<=statement_timestamp()
 )
 select coalesce(jsonb_agg(to_jsonb(p) order by p.inicio_utc desc),'[]'::jsonb) from pendencias p
$$;

revoke all on function public.gc_cobrar_encontro(uuid,uuid,date,text),public.gc_historico_cobrancas(uuid,date,date),public.gc_meus_lembretes()
 from public,anon,authenticated,service_role;
grant execute on function public.gc_cobrar_encontro(uuid,uuid,date,text),public.gc_historico_cobrancas(uuid,date,date),public.gc_meus_lembretes() to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values('acompanhamento-gc','Gestão de GCs','Avisos no sistema após o horário previsto e registro de cobranças pela coordenação.',
 'Fluxo de encontros e pendências','0.5.0-rc.9','0.5.0-rc.10','A designar',date '2026-12-02');

-- Origem: 20261203001658_adendo08_sessao_prazo_frequencia_rc11.sql
create table genesis_private.sessoes_modo_gestao (
 sessao_id uuid primary key references auth.sessions(id) on delete cascade,
 ativada_em timestamptz not null default statement_timestamp()
);
alter table genesis_private.sessoes_modo_gestao enable row level security;
revoke all on genesis_private.sessoes_modo_gestao from public,anon,authenticated,service_role;

create or replace function genesis_private.sessao_elegivel_para_modo() returns uuid
language sql stable security definer set search_path='' as $$
 select s.id
 from auth.sessions s join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
 where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
   and coalesce(auth.jwt()->>'aal','') in ('aal1','aal2')
   and (s.not_after is null or s.not_after>statement_timestamp())
   and (
     exists(select 1 from genesis_private.atribuicoes_acesso a
       where a.usuario_id=u.usuario_id and a.inicio_em<=statement_timestamp() and a.revogado_em is null
       and (a.escopo='global' or exists(select 1 from public.campus c where c.ativo and c.campus_id=a.campus_id)))
     or exists(select 1 from genesis_private.liderancas_eixo l
       left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
       left join public.campus c on c.campus_id=v.campus_id
       where l.pessoa_id=u.pessoa_id and l.inicio_em<=statement_timestamp()
       and (l.fim_em is null or l.fim_em>statement_timestamp())
       and (l.vinculo_local_id is null or (c.ativo and v.pessoa_id=u.pessoa_id and v.inicio_em<=statement_timestamp()
         and (v.fim_em is null or v.fim_em>statement_timestamp()))))
     or exists(select 1 from genesis_private.gc_liderancas l join genesis_private.gcs g using(gc_id)
       where l.pessoa_id=u.pessoa_id and l.inicio<=statement_timestamp() and l.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,g.campus_id))
     or exists(select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes p on p.id=c.supervisao
       where c.coordenador=u.pessoa_id and c.inicio<=statement_timestamp() and c.fim is null and p.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,c.campus_id))
     or exists(select 1 from genesis_private.gc_supervisoes p
       where u.pessoa_id in (p.pastor,p.supervisor) and p.inicio<=statement_timestamp() and p.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,p.campus_id))
   )
$$;

create or replace function genesis_private.modo_genesiano_ativo() returns boolean
language sql stable security definer set search_path='' as $$
 select not exists(select 1 from genesis_private.sessoes_modo_gestao m
   where m.sessao_id=genesis_private.sessao_elegivel_para_modo())
$$;

create or replace function public.alternar_modo_sessao(op uuid,genesiano boolean) returns jsonb
language plpgsql security definer set search_path='' as $$
declare sessao uuid:=genesis_private.sessao_elegivel_para_modo(); cmd jsonb;
begin
 if sessao is null or genesiano is null then
   raise exception 'Alternância indisponível para esta sessão' using errcode='42501';
 end if;
 perform 1 from auth.sessions s where s.id=sessao for update;
 if genesis_private.sessao_elegivel_para_modo() is distinct from sessao then
   raise exception 'Alternância indisponível para esta sessão' using errcode='42501';
 end if;
 cmd:=jsonb_build_array(sessao,genesiano);
 if genesis_private.iniciar('alternar_modo_sessao',op,cmd) is not null then return public.contexto_modo_sessao(); end if;
 if genesiano then
   delete from genesis_private.sessoes_modo_gestao m where m.sessao_id=sessao;
 else
   insert into genesis_private.sessoes_modo_gestao(sessao_id) values(sessao) on conflict do nothing;
 end if;
 perform genesis_private.auditar('alternar_modo_sessao',op,cmd,'sessao',sessao,null,null);
 return public.contexto_modo_sessao();
end;
$$;

create function genesis_private.gc_frequencia_incompleta(grupo uuid,encontro uuid,dia_original date) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from genesis_private.gc_participacoes v
   join genesis_private.gcs g on g.gc_id=v.gc_id join public.campus c on c.campus_id=g.campus_id
   where v.gc_id=grupo and (v.iniciada_em at time zone c.fuso_iana)::date<=dia_original
     and (v.encerrada_em is null or (v.encerrada_em at time zone c.fuso_iana)::date>=dia_original)
     and not exists(select 1 from genesis_private.gc_frequencias f where f.encontro_id=encontro
       and f.pessoa_id=v.pessoa_id and f.situacao in ('presente','ausente','justificada')))
$$;

create function genesis_private.gc_lancamento_pendente(grupo uuid,encontro uuid,dia_original date,
  inicio timestamptz,situacao text) returns boolean
language sql stable security definer set search_path='' as $$
 select inicio+interval '24 hours'<=statement_timestamp()
   and (situacao in ('sem_registro','reagendado') or
     (situacao='realizado' and genesis_private.gc_frequencia_incompleta(grupo,encontro,dia_original)))
$$;

revoke all on function genesis_private.gc_frequencia_incompleta(uuid,uuid,date),
 genesis_private.gc_lancamento_pendente(uuid,uuid,date,timestamptz,text)
 from public,anon,authenticated,service_role;

create or replace function public.gc_meus_lembretes() returns jsonb
language sql stable security definer set search_path='' as $$
 with lideranca as (
   select g.gc_id,g.nome,g.campus_id,l.inicio,
     (statement_timestamp() at time zone c.fuso_iana)::date hoje,
     (l.inicio at time zone c.fuso_iana)::date inicio_local
   from genesis_private.usuarios u join genesis_private.gc_liderancas l using(pessoa_id)
   join genesis_private.gcs g using(gc_id) join public.campus c using(campus_id)
   where u.usuario_id=genesis_private.ator() and l.fim is null and l.inicio<=statement_timestamp()
   and genesis_private.gc_competencia(g.gc_id)>0
 ), pendencias as (
   select l.nome,l.campus_id,x.dia,x.inicio_utc,x.id,l.gc_id,
     (select jsonb_build_object('data',c.criada_em,'mensagem',c.mensagem)
      from genesis_private.gc_cobrancas c where c.gc_id=l.gc_id and c.dia=x.dia
      order by c.criada_em desc,c.id desc limit 1) cobranca
   from lideranca l
   cross join lateral generate_series(0,greatest(0,(l.hoje-l.inicio_local)/90)) periodos(n)
   cross join lateral genesis_private.gc_slots(l.gc_id,l.inicio_local+90*periodos.n,
     least(l.hoje,l.inicio_local+90*periodos.n+89)) x
   where genesis_private.gc_lancamento_pendente(l.gc_id,x.id,x.dia,x.inicio_utc,x.situacao)
 )
 select coalesce(jsonb_agg(to_jsonb(p) order by p.inicio_utc desc),'[]'::jsonb) from pendencias p
$$;

create or replace function public.gc_cobrar_encontro(op uuid,grupo uuid,dia_previsto date,mensagem text) returns uuid
language plpgsql security definer set search_path='' as $$
declare id uuid; campus uuid; comando jsonb:=jsonb_build_array(grupo,dia_previsto,nullif(btrim(mensagem),''));
begin
 if genesis_private.gc_competencia(grupo)<2 then
   raise exception 'Cobrança indisponível para este grupo' using errcode='42501';
 end if;
 id:=genesis_private.iniciar('gc_cobrar_encontro',op,comando);
 if id is not null then return id; end if;
 select g.campus_id into strict campus from genesis_private.gcs g where g.gc_id=grupo for update;
 if not exists(select 1 from genesis_private.gc_slots(grupo,dia_previsto,dia_previsto) s
   where genesis_private.gc_lancamento_pendente(grupo,s.id,s.dia,s.inicio_utc,s.situacao)) then
   raise exception 'O encontro não tem lançamento pendente' using errcode='22023';
 end if;
 insert into genesis_private.gc_cobrancas(gc_id,dia,autor,mensagem)
 values(grupo,dia_previsto,genesis_private.ator(),nullif(btrim(mensagem),'')) returning gc_cobrancas.id into id;
 perform genesis_private.auditar('gc_cobrar_encontro',op,comando,'gc_cobranca',id,campus,null);
 return id;
end;
$$;

create function genesis_private.gc_resumo_frequencia(encontro uuid,data_encontro date) returns jsonb
language sql stable security definer set search_path='' as $$
 with presencas as (
  select extract(year from age(data_encontro,p.nascimento))::int idade
   from genesis_private.gc_frequencias f
   left join genesis_private.cadastro_pessoal p on p.pessoa_id=f.pessoa_id and p.nascimento<=data_encontro
   where f.encontro_id=encontro and f.situacao='presente'
 )
 select jsonb_build_object(
  'principal',count(*) filter(where idade>=12),
  'adolescentes',count(*) filter(where idade between 12 and 16),
  'criancas',count(*) filter(where idade<=11),
  'sem_idade',count(*) filter(where idade is null),
  'total',count(*)) from presencas
$$;
revoke all on function genesis_private.gc_resumo_frequencia(uuid,date) from public,anon,authenticated,service_role;

create or replace function public.gc_encontros(grupo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Encontros indisponíveis' using errcode='42501'; end if;
 if de is null or ate is null or ate-de not between 0 and 93 then raise exception 'Período inválido' using errcode='22023'; end if;
 return coalesce((select jsonb_agg(to_jsonb(x)||jsonb_build_object('prazo',x.inicio_utc+interval '24 hours',
   'pendente',genesis_private.gc_lancamento_pendente(grupo,x.id,x.dia,x.inicio_utc,x.situacao),
   'frequencia',case when x.situacao='realizado' then genesis_private.gc_resumo_frequencia(x.id,
     coalesce(x.novo_horario::date,x.dia)) end)) from genesis_private.gc_slots(grupo,de,ate) x),'[]'::jsonb);
end;
$$;

create or replace function public.gc_pendencias(campus_alvo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if de is null or ate is null or ate-de not between 0 and 93 then raise exception 'Período inválido' using errcode='22023'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',g.gc_id,'nome',g.nome,'coordenacao',e.coordenacao,
   'lideres',coalesce((select string_agg(p.nome,', ' order by p.nome) from genesis_private.gc_liderancas l
    join public.pessoas p using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null),''),
   'previstos',x.previstos,'realizados',x.realizados,'nao_realizados',x.nao_realizados,'sem_registro',x.sem_registro,'pendentes',x.pendentes,
   'reagendados',x.reagendados,'visitantes',x.visitantes,
   'prolongado',g.ativo and coalesce((select max(r.dia) from genesis_private.gc_encontros_registros r where r.gc_id=g.gc_id and r.situacao='realizado'),g.criado_em::date)<=current_date-30)
   order by g.nome)
  from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
  cross join lateral (select count(*) previstos,count(*) filter(where s.situacao='realizado') realizados,
    count(*) filter(where s.situacao='nao_realizado') nao_realizados,
    count(*) filter(where s.situacao='sem_registro' or (s.situacao='reagendado' and s.inicio_utc<statement_timestamp())) sem_registro,

    count(*) filter(where genesis_private.gc_lancamento_pendente(g.gc_id,s.id,s.dia,s.inicio_utc,s.situacao)) pendentes,
    count(*) filter(where s.situacao='reagendado') reagendados,
    coalesce(sum(s.visitantes) filter(where s.situacao='realizado'),0) visitantes
    from genesis_private.gc_slots(g.gc_id,de,ate) s) x
  where g.campus_id=campus_alvo and genesis_private.gc_competencia(g.gc_id)>0),'[]'::jsonb);
end;
$$;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('sessao-inicial','Usuários e Permissões','Sessões novas operam em Modo Genesiano até ativação explícita da Gestão.','Modo Genesiano','0.5.0-rc.10','0.5.0-rc.11','A designar',date '2026-12-02'),
 ('prazo-gc','Gestão de GCs','Cobrança e pendência após 24 horas do horário previsto para realização e frequência.','Fluxo de encontros e pendências','0.5.0-rc.10','0.5.0-rc.11','A designar',date '2026-12-02');

create or replace function public.gc_frequencia(encontro uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 with dados as (
   select e.*,c.fuso_iana from genesis_private.gc_encontros_registros e
   join genesis_private.gcs g using(gc_id) join public.campus c using(campus_id)
   where e.encontro_id=encontro and e.situacao='realizado' and genesis_private.gc_competencia(e.gc_id)>0
 ), pessoas as (
   select f.pessoa_id,f.situacao from dados e join genesis_private.gc_frequencias f using(encontro_id)
   union all
   select distinct v.pessoa_id,'pendente' from dados e join genesis_private.gc_participacoes v using(gc_id)
    where (v.iniciada_em at time zone e.fuso_iana)::date<=e.dia
    and (v.encerrada_em is null or (v.encerrada_em at time zone e.fuso_iana)::date>=e.dia)
    and not exists(select 1 from genesis_private.gc_frequencias f where f.encontro_id=e.encontro_id and f.pessoa_id=v.pessoa_id)
 )
 select coalesce(jsonb_agg(jsonb_build_object('pessoa',p.pessoa_id,'nome',p.nome,'situacao',f.situacao) order by p.nome),'[]'::jsonb)
 from pessoas f join public.pessoas p using(pessoa_id)
$$;

create or replace function public.gc_frequencia_salvar(op uuid,encontro uuid,pessoa uuid,estado text)
returns uuid language plpgsql security definer set search_path='' as $$
declare grupo uuid; campus uuid; dia_encontro date; fuso text; id uuid; cmd jsonb:=jsonb_build_array(encontro,pessoa,estado);
begin
 select e.gc_id,g.campus_id,e.dia,c.fuso_iana into grupo,campus,dia_encontro,fuso from genesis_private.gc_encontros_registros e
 join genesis_private.gcs g using(gc_id) join public.campus c using(campus_id) where e.encontro_id=encontro and e.situacao='realizado';
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Frequência indisponível' using errcode='42501'; end if;
 id:=genesis_private.iniciar('gc_frequencia_salvar',op,cmd); if id is not null then return id; end if;
 if not genesis_private.gc_genesiano(pessoa,campus) or estado is null or estado not in ('presente','ausente','justificada','visitante')
  or ((estado<>'visitante') <> exists(select 1 from genesis_private.gc_participacoes v where v.gc_id=grupo and v.pessoa_id=pessoa
     and (v.iniciada_em at time zone fuso)::date<=dia_encontro and (v.encerrada_em is null or (v.encerrada_em at time zone fuso)::date>=dia_encontro))) then
   raise exception 'A frequência precisa corresponder ao vínculo ou à condição de visitante' using errcode='22023';
 end if;
 insert into genesis_private.gc_frequencias(encontro_id,pessoa_id,situacao,autor)
 values(encontro,pessoa,estado,genesis_private.ator())
 on conflict(encontro_id,pessoa_id) do update set situacao=excluded.situacao,autor=excluded.autor,atualizada_em=statement_timestamp();
 perform genesis_private.auditar('gc_frequencia_salvar',op,cmd,'encontro_gc',encontro,campus,null);
 return encontro;
end;
$$;

create or replace function public.gc_estrutura(campus_alvo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object('admin',genesis_private.permite('gestao',campus_alvo),
   'supervisoes',coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'nome',s.nome,'pastor',p.nome,'supervisor',q.nome))
     from genesis_private.gc_supervisoes s join public.pessoas p on p.pessoa_id=s.pastor
     join public.pessoas q on q.pessoa_id=s.supervisor
     where s.campus_id=campus_alvo and s.fim is null and (genesis_private.permite('gestao',campus_alvo) or exists(
       select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_estrutura_grupos e on e.coordenacao=c.id
       where c.supervisao=s.id and c.fim is null and e.fim is null and genesis_private.gc_competencia(e.gc_id)>0))),'[]'::jsonb),
   'coordenacoes',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'nome',c.nome,'supervisao',c.supervisao,'coordenador',p.nome))
     from genesis_private.gc_coordenacoes c join public.pessoas p on p.pessoa_id=c.coordenador
     where c.campus_id=campus_alvo and c.fim is null and (genesis_private.permite('gestao',campus_alvo) or exists(
       select 1 from genesis_private.gc_estrutura_grupos e where e.coordenacao=c.id and e.fim is null and genesis_private.gc_competencia(e.gc_id)>0))),'[]'::jsonb),
   'grupos',coalesce((select jsonb_agg(jsonb_build_object('id',g.gc_id,'nome',g.nome,'ativo',g.ativo,'coordenacao',e.coordenacao,
     'perfil',g.perfil,'endereco_autorizado',g.endereco_autorizado,'data_inicio',g.data_inicio,'capacidade',g.capacidade_referencia,
     'capacidade_contagem',(select count(*) from genesis_private.gc_participacoes v
       join genesis_private.cadastro_pessoal p using(pessoa_id)
       join public.campus c on c.campus_id=g.campus_id
       where v.gc_id=g.gc_id and v.encerrada_em is null and genesis_private.gc_genesiano(v.pessoa_id,g.campus_id)
       and p.nascimento<=((statement_timestamp() at time zone c.fuso_iana)::date-interval '12 years')::date),
     'competencia',genesis_private.gc_competencia(g.gc_id),'vinculados',(select count(*) from genesis_private.gc_participacoes v
       where v.gc_id=g.gc_id and v.encerrada_em is null and genesis_private.gc_genesiano(v.pessoa_id,g.campus_id)),
     'lideres',coalesce((select jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome))
       from genesis_private.gc_liderancas l join public.pessoas p using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null),'[]'::jsonb))
     order by g.nome) from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
     where g.campus_id=campus_alvo and genesis_private.gc_competencia(g.gc_id)>0),'[]'::jsonb))
$$;

-- Origem: 20261203010441_adendo09_2fa_e_ciclo_escala_rc12.sql
CREATE OR REPLACE FUNCTION public.cadastrar_funcao_ministerial(op uuid, componente uuid, nome text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare registro uuid; cmd jsonb:=jsonb_build_array(componente,btrim(nome));
begin
 if not genesis_private.permite('gestao',null) then raise exception 'Catálogo restrito à United' using errcode='42501'; end if;
 registro:=genesis_private.iniciar('cadastrar_funcao_ministerial',op,cmd);
 if registro is not null then return registro; end if;
 insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(componente,btrim(nome)) returning funcao_id into registro;
 perform genesis_private.auditar('cadastrar_funcao_ministerial',op,cmd,'funcao_ministerial',registro,null,null);
 return registro;
end;
$function$;

CREATE OR REPLACE FUNCTION public.conceder_acesso(op uuid, usuario_alvo uuid, campus_alvo uuid, novo_papel text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dados jsonb := jsonb_build_array(usuario_alvo,campus_alvo,novo_papel);
begin
  id := genesis_private.iniciar('conceder',op,dados);
  -- Papéis globais usam processo administrativo nominal fora desta RPC.
  if campus_alvo is null or usuario_alvo=genesis_private.ator()
     or not genesis_private.permite('acessos',campus_alvo) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if novo_papel in ('admin_campus','auditor') then
    perform genesis_private.exigir_totp_recente();
  end if;
  if id is not null then return id; end if;
  insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
    values(usuario_alvo,campus_alvo,'campus',novo_papel,genesis_private.ator()) returning atribuicao_id into id;
  perform genesis_private.auditar('conceder',op,dados,'atribuicao',id,campus_alvo,null);
  return id;
end $function$;

CREATE OR REPLACE FUNCTION public.consultar_auditoria(campus_alvo uuid DEFAULT NULL::uuid)
 RETURNS TABLE(evento_id uuid, acao text, ocorrido_em timestamp with time zone, resultado text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not genesis_private.permite('auditar',campus_alvo) then
    raise exception 'Operação indisponível' using errcode='42501';
  end if;
  return query select e.evento_id,e.acao,e.ocorrido_em,e.resultado from genesis_private.eventos_auditoria e
  where genesis_private.permite('auditar',campus_alvo)
    and (campus_alvo is null or e.campus_id=campus_alvo or e.campus_destino_id=campus_alvo)
  order by e.ocorrido_em desc,e.evento_id limit 100;
end
$function$;

CREATE OR REPLACE FUNCTION public.gc_estrutura_salvar(op uuid, campus_alvo uuid, acao text, dados jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dono uuid:=(dados->>'pessoa')::uuid; pastor_id uuid:=(dados->>'pastor')::uuid;
 grupo uuid:=(dados->>'grupo')::uuid; pai uuid:=(dados->>'pai')::uuid; cmd jsonb:=jsonb_build_array(campus_alvo,acao,dados);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Organização de GCs indisponível' using errcode='42501';
 end if;
 id:=genesis_private.iniciar('gc_estrutura_salvar',op,cmd);
 if id is not null then return id; end if;
 if acao in ('supervisao','coordenacao','lider') and
   (not genesis_private.gc_genesiano(dono,campus_alvo) or not exists(select 1 from genesis_private.cadastro_pessoal p
     where p.pessoa_id=dono and p.nascimento<=current_date-interval '18 years')) then
   raise exception 'A pessoa precisa ter 18 anos e vínculo ativo neste campus' using errcode='22023';
 end if;
 if acao in ('grupo','lider','retirar_lider') and
    not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo) then
   raise exception 'GC indisponível neste campus' using errcode='22023';
 end if;
 case acao
 when 'supervisao' then
  if not genesis_private.gc_genesiano(pastor_id,campus_alvo) then raise exception 'Pastor sem vínculo no campus' using errcode='22023'; end if;
  insert into genesis_private.gc_supervisoes(campus_id,nome,pastor,supervisor)
  values(campus_alvo,btrim(dados->>'nome'),pastor_id,dono) returning gc_supervisoes.id into id;
 when 'coordenacao' then
  insert into genesis_private.gc_coordenacoes(campus_id,supervisao,nome,coordenador)
  select campus_alvo,s.id,btrim(dados->>'nome'),dono from genesis_private.gc_supervisoes s where s.id=pai and s.campus_id=campus_alvo and s.fim is null
  returning gc_coordenacoes.id into id;
 when 'grupo' then
  if not exists(select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes s on s.id=c.supervisao
    where c.id=pai and c.campus_id=campus_alvo and c.fim is null and s.fim is null) then
   raise exception 'Coordenação indisponível' using errcode='22023';
  end if;
  update genesis_private.gc_estrutura_grupos e set fim=statement_timestamp() where e.gc_id=grupo and e.fim is null;
  insert into genesis_private.gc_estrutura_grupos(gc_id,coordenacao) values(grupo,pai) returning gc_estrutura_grupos.id into id;
 when 'lider' then
  insert into genesis_private.gc_liderancas(gc_id,pessoa_id) values(grupo,dono) returning gc_liderancas.id into id;
 when 'retirar_lider' then
  update genesis_private.gc_liderancas l set fim=statement_timestamp()
   where l.gc_id=grupo and l.pessoa_id=dono and l.fim is null returning l.id into id;
 when 'encerrar_coordenacao' then
  if exists(select 1 from genesis_private.gc_estrutura_grupos e where e.coordenacao=pai and e.fim is null) then
    raise exception 'Transfira os GCs antes de encerrar a coordenação' using errcode='22023';
  end if;
  update genesis_private.gc_coordenacoes c set fim=statement_timestamp() where c.id=pai and c.campus_id=campus_alvo and c.fim is null returning c.id into id;
 when 'encerrar_supervisao' then
  if exists(select 1 from genesis_private.gc_coordenacoes c where c.supervisao=pai and c.fim is null) then
    raise exception 'Encerre as coordenações antes de encerrar a supervisão' using errcode='22023';
  end if;
  update genesis_private.gc_supervisoes s set fim=statement_timestamp() where s.id=pai and s.campus_id=campus_alvo and s.fim is null returning s.id into id;
 else raise exception 'Ação inválida' using errcode='22023';
 end case;
 if id is null then raise exception 'Atribuição indisponível' using errcode='22023'; end if;
 perform genesis_private.auditar('gc_estrutura_salvar',op,cmd,'estrutura_gc',id,campus_alvo,null);
 return id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.registrar_situacao(op uuid, alvo uuid, situacao text, versao_esperada integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; seq integer; dados jsonb := jsonb_build_array(alvo,situacao,versao_esperada);
begin
  id := genesis_private.iniciar('situacao',op,dados);
  if not genesis_private.permite('gestao',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if id is not null then return id; end if;
  if situacao = 'frequentador' then
    raise exception 'A situação Frequentador está restrita ao histórico legado' using errcode = '22023';
  end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  select coalesce(max(sequencia),0)+1 into seq from genesis_private.historico_situacao_eclesiastica where pessoa_id=alvo;
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,sequencia)
    values(alvo,situacao,genesis_private.ator(),seq) returning historico_id into id;
  perform genesis_private.auditar('situacao',op,dados,'historico_situacao',id,null,null);
  return id;
end $function$;

CREATE OR REPLACE FUNCTION public.revisar_autocadastro(op uuid, solicitacao uuid, campus_alvo uuid, aprovar boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a genesis_private.autocadastros%rowtype; pid uuid; resposta uuid;
  cmd jsonb:=jsonb_build_array(solicitacao,campus_alvo,aprovar);
begin
  if not genesis_private.pessoas_admin(campus_alvo) or aprovar is null then raise exception 'Operação indisponível' using errcode='42501';end if;
  resposta:=genesis_private.iniciar('revisar_autocadastro',op,cmd);
  if resposta is not null then return resposta;end if;
  select * into a from genesis_private.autocadastros where solicitacao_id=solicitacao and campus_id=campus_alvo for update;
  if not found or a.estado<>'pendente' then raise exception 'Solicitação indisponível' using errcode='22023';end if;
  if aprovar then
    if a.autor_auth_id is null then raise exception 'Conta do solicitante indisponível' using errcode='22023';end if;
    if a.responsavel_id is null and exists(select 1 from genesis_private.usuarios where auth_user_id=a.autor_auth_id) then
      raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';
    end if;
    pid:=genesis_private.criar_pessoa_ficha(campus_alvo,a.dados,a.responsavel_id);
    if a.responsavel_id is null then
      insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a.autor_auth_id,pid,true);
    end if;
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,
        forma,aceito_em,registrado_em,registrado_por_usuario_id)
      select pid,t,coalesce(a.responsavel_id,pid),case when a.responsavel_id is null then 'propria_pessoa' else 'responsavel_legal' end,
        'digital',a.enviado_em,clock_timestamp(),genesis_private.ator() from unnest(array[a.termo_sistema,a.termo_genesiano]) t where t is not null;
  end if;
  update genesis_private.autocadastros set estado=case when aprovar then 'aprovado' else 'recusado' end,
    dados=null,pessoa_id=pid,revisado_em=statement_timestamp() where solicitacao_id=solicitacao;
  perform genesis_private.auditar('revisar_autocadastro',op,cmd,'autocadastro',solicitacao,campus_alvo,null);
  return solicitacao;
end $function$;

CREATE OR REPLACE FUNCTION public.revogar_acesso(op uuid, alvo uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; campus_alvo uuid; papel_alvo text; dados jsonb := jsonb_build_array(alvo);
begin
  id := genesis_private.iniciar('revogar',op,dados);
  if not genesis_private.permite('acessos',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  select a.papel into papel_alvo from genesis_private.atribuicoes_acesso a
   where a.atribuicao_id=alvo for update;
  if papel_alvo in ('admin_campus','auditor','united_gestao','united_acessos') then
    perform genesis_private.exigir_totp_recente();
  end if;
  if id is not null then return id; end if;
  update genesis_private.atribuicoes_acesso set revogado_em=clock_timestamp(),revogado_por_usuario_id=genesis_private.ator()
    where atribuicao_id=alvo and revogado_em is null returning campus_id into campus_alvo;
  if not found then raise exception 'Atribuição indisponível' using errcode='22023'; end if;
  perform genesis_private.auditar('revogar',op,dados,'atribuicao',alvo,campus_alvo,null);
  return alvo;
end $function$;

CREATE OR REPLACE FUNCTION public.transferir_vinculo(op uuid, alvo uuid, origem uuid, destino uuid, versao_esperada integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; anterior uuid; instante timestamptz; dados jsonb := jsonb_build_array(alvo,origem,destino,versao_esperada);
begin
  id := genesis_private.iniciar('transferir',op,dados);
  if origem is null or destino is null or origem=destino or not genesis_private.permite('gestao',origem)
     or not genesis_private.permite('gestao',destino) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if id is not null then return id; end if;
  if exists(select 1 from genesis_private.vinculos_pessoa_campus where pessoa_id=alvo and campus_id=destino and fim_em is null) then
    raise exception 'Destino já possui vínculo vigente' using errcode='23505';
  end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  instante := clock_timestamp();
  update genesis_private.vinculos_pessoa_campus set fim_em=instante,
    encerrado_por_usuario_id=genesis_private.ator(),motivo_encerramento='transferencia'
    where pessoa_id=alvo and campus_id=origem and fim_em is null and inicio_em<instante
    returning vinculo_id into anterior;
  if not found then raise exception 'Origem sem vínculo vigente' using errcode='22023'; end if;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em,origem_vinculo_id,autorizacao_simultanea)
    select alvo,destino,instante,anterior,autorizacao_simultanea
    from genesis_private.vinculos_pessoa_campus where vinculo_id=anterior returning vinculo_id into id;
  perform genesis_private.auditar('transferir',op,dados,'vinculo',id,origem,destino);
  return id;
end $function$;
create function genesis_private.escala_limites_ciclo(data_local date) returns jsonb
language sql immutable strict set search_path='' as $$
 with mes as (
  select (date_trunc('month',data_local::timestamp)+interval '1 month')::date proximo
 ), ciclo as (
  select proximo,proximo-11 as abertura,proximo-7 as ajustes,proximo-4 as publicacao from mes
 )
 select jsonb_build_object('mes_servico',proximo,'abertura',abertura,'ajustes',ajustes,
   'publicar_ate',publicacao,'fase',case
     when data_local<abertura then 'aguardando'
     when data_local<ajustes then 'autoescala'
     when data_local<publicacao then 'ajustes'
     when data_local=publicacao then 'publicacao'
     else 'prazo_encerrado' end)
 from ciclo
$$;

create function public.escala_ciclo_mensal(campus_alvo uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare fuso text;
begin
 if campus_alvo is null or not genesis_private.pode_consultar_mapa(campus_alvo) then
   raise exception 'Ciclo mensal indisponível' using errcode='42501';
 end if;
 select c.fuso_iana into strict fuso from public.campus c where c.campus_id=campus_alvo and c.ativo;
 return genesis_private.escala_limites_ciclo((statement_timestamp() at time zone fuso)::date)
   ||jsonb_build_object('fuso',fuso);
end;
$$;
revoke all on function genesis_private.escala_limites_ciclo(date),public.escala_ciclo_mensal(uuid)
 from public,anon,authenticated,service_role;
grant execute on function public.escala_ciclo_mensal(uuid) to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('mfa-operacoes','Segurança e 2FA','Operações ordinárias dispensam desafio TOTP. Permissões administrativas críticas continuam protegidas.',
 'Matriz de segurança e 2FA','0.5.0-rc.11','0.5.0-rc.12','A designar',date '2026-12-02'),
 ('ciclo-mensal','Elaboração de Escalas','Painel da Agenda apresenta calendário calculado pelo fuso local para o ciclo mensal.',
 'Ciclo mensal de Escalas','0.5.0-rc.11','0.5.0-rc.12','A designar',date '2026-12-02');

-- Origem: 20261203011730_visitas_e_ausencias_gc_rc13.sql
create table genesis_private.gc_visitas (
 encontro uuid not null references genesis_private.gc_encontros_registros(encontro_id),
 pessoa uuid not null references public.pessoas(pessoa_id),
 campus_origem uuid not null references public.campus(campus_id),
 gc_origem uuid references genesis_private.gcs(gc_id),
 criado_em timestamptz not null default statement_timestamp(),
 primary key(encontro,pessoa)
);
create table genesis_private.gc_avisos_visita (
 encontro uuid not null,
 pessoa uuid not null,
 destinatario uuid not null references public.pessoas(pessoa_id),
 primary key(encontro,pessoa,destinatario),
 foreign key(encontro,pessoa) references genesis_private.gc_visitas(encontro,pessoa)
);
create index gc_avisos_visita_destinatario on genesis_private.gc_avisos_visita(destinatario);
create index gc_visitas_pessoa on genesis_private.gc_visitas(pessoa,criado_em desc);
alter table genesis_private.gc_visitas enable row level security;
alter table genesis_private.gc_avisos_visita enable row level security;
revoke all on genesis_private.gc_visitas,genesis_private.gc_avisos_visita from public,anon,authenticated,service_role;

create function public.gc_origens_visita(grupo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',c.campus_id,'nome',c.nome) order by c.nome),'[]'::jsonb)
 from public.campus c where c.ativo and genesis_private.gc_competencia(grupo)>0
$$;

create function public.gc_localizar_visitante(grupo uuid,campus_origem uuid,nome_completo text) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome)),'[]'::jsonb)
 from public.pessoas p
 join genesis_private.vinculos_pessoa_campus v using(pessoa_id)
 where v.campus_id=campus_origem and v.fim_em is null and v.inicio_em<=statement_timestamp()
   and genesis_private.gc_competencia(grupo)>0 and length(btrim(nome_completo)) between 4 and 200
   and lower(p.nome)=lower(btrim(nome_completo)) and genesis_private.gc_genesiano(p.pessoa_id,campus_origem)
$$;

create function public.gc_registrar_visita(op uuid,encontro uuid,pessoa uuid,campus_origem uuid) returns uuid
language plpgsql security definer set search_path='' as $$
declare grupo_visitado uuid; campus_visitado uuid; grupo_origem uuid; dia date; fuso text; id uuid;
 comando jsonb:=jsonb_build_array(encontro,pessoa,campus_origem);
begin
 select e.gc_id,g.campus_id,e.dia,c.fuso_iana into grupo_visitado,campus_visitado,dia,fuso
 from genesis_private.gc_encontros_registros e join genesis_private.gcs g using(gc_id)
 join public.campus c using(campus_id)
 where e.encontro_id=encontro and e.situacao='realizado' for update of e;
 if genesis_private.gc_competencia(grupo_visitado)<1 then
   raise exception 'Registro de visita indisponível' using errcode='42501';
 end if;
 id:=genesis_private.iniciar('gc_registrar_visita',op,comando);
 if id is not null then return id; end if;
 if campus_origem is null or not genesis_private.gc_genesiano(pessoa,campus_origem)
  or exists(select 1 from genesis_private.gc_participacoes v
    where v.gc_id=grupo_visitado and v.pessoa_id=pessoa
    and (v.iniciada_em at time zone fuso)::date<=dia and
    (v.encerrada_em is null or (v.encerrada_em at time zone fuso)::date>=dia))
  or exists(select 1 from genesis_private.gc_frequencias f where f.encontro_id=encontro and f.pessoa_id=pessoa
    and f.situacao<>'visitante') then
   raise exception 'Genesiano indisponível para visita. Confira sua congregação e o vínculo no encontro.' using errcode='22023';
 end if;
 select g.gc_id into grupo_origem from genesis_private.gc_participacoes v join genesis_private.gcs g using(gc_id)
 where v.pessoa_id=pessoa and v.encerrada_em is null and g.campus_id=campus_origem and g.gc_id<>grupo_visitado;
 insert into genesis_private.gc_visitas(encontro,pessoa,campus_origem,gc_origem)
 values(encontro,pessoa,campus_origem,grupo_origem) on conflict on constraint gc_visitas_pkey do nothing;
 if found then
   insert into genesis_private.gc_frequencias(encontro_id,pessoa_id,situacao,autor)
   values(encontro,pessoa,'visitante',genesis_private.ator()) on conflict(encontro_id,pessoa_id) do nothing;
   insert into genesis_private.gc_avisos_visita(encontro,pessoa,destinatario)
   select encontro,pessoa,r.destinatario from (
    select l.pessoa_id destinatario from genesis_private.gc_liderancas l
      where l.gc_id=grupo_origem and l.inicio<=statement_timestamp() and l.fim is null
    union
    select c.coordenador from genesis_private.gc_estrutura_grupos a
      join genesis_private.gc_coordenacoes c on c.id=a.coordenacao
      where a.gc_id=grupo_origem and a.fim is null and c.fim is null
    union
    select s.pastor from genesis_private.gc_supervisoes s
      where campus_origem<>campus_visitado and s.campus_id=campus_origem and s.fim is null
   ) r where genesis_private.gc_genesiano(r.destinatario,campus_origem);
 end if;
 perform genesis_private.auditar('gc_registrar_visita',op,comando,'encontro_gc',encontro,campus_visitado,campus_origem);
 return encontro;
end;
$$;

create function public.gc_avisos_visitas(pessoal boolean default false) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('dia',coalesce(e.novo_horario::date,e.dia),
   'pessoa',p.nome,'gc_origem',o.nome,'gc_visitado',g.nome,'campus_origem',v.campus_origem,
   'congregacao_visitada',c.nome) order by e.dia desc),'[]'::jsonb)
 from (
   select v.* from genesis_private.gc_visitas v join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
   where pessoal and v.pessoa=u.pessoa_id
   union all
   select v.* from genesis_private.gc_avisos_visita a
   join genesis_private.gc_visitas v using(encontro,pessoa)
   join genesis_private.usuarios u on u.pessoa_id=a.destinatario and u.usuario_id=genesis_private.ator()
   where not pessoal and not genesis_private.modo_genesiano_ativo()
     and genesis_private.gc_genesiano(u.pessoa_id,v.campus_origem)
     and (exists(select 1 from genesis_private.gc_liderancas l
        where l.gc_id=v.gc_origem and l.pessoa_id=u.pessoa_id and l.inicio<=statement_timestamp() and l.fim is null)
       or exists(select 1 from genesis_private.gc_estrutura_grupos h join genesis_private.gc_coordenacoes q on q.id=h.coordenacao
        where h.gc_id=v.gc_origem and h.fim is null and q.fim is null and q.coordenador=u.pessoa_id)
       or exists(select 1 from genesis_private.gc_supervisoes s join genesis_private.gc_encontros_registros y on y.encontro_id=v.encontro
        join genesis_private.gcs dest on dest.gc_id=y.gc_id where dest.campus_id<>v.campus_origem
        and s.campus_id=v.campus_origem and s.pastor=u.pessoa_id and s.fim is null))
 ) v join genesis_private.gc_encontros_registros e on e.encontro_id=v.encontro
 join genesis_private.gcs g on g.gc_id=e.gc_id join public.campus c on c.campus_id=g.campus_id
 join public.pessoas p on p.pessoa_id=v.pessoa left join genesis_private.gcs o on o.gc_id=v.gc_origem
 where e.situacao='realizado'
$$;

revoke all on function public.gc_origens_visita(uuid),public.gc_localizar_visitante(uuid,uuid,text),
 public.gc_registrar_visita(uuid,uuid,uuid,uuid),public.gc_avisos_visitas(boolean) from public,anon,authenticated,service_role;
grant execute on function public.gc_origens_visita(uuid),public.gc_localizar_visitante(uuid,uuid,text),
 public.gc_registrar_visita(uuid,uuid,uuid,uuid),public.gc_avisos_visitas(boolean) to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values('visitas-entre-congregacoes','Gestão de GCs','Registro de visitas nominais de Genesianos com origem, histórico e avisos internos deduplicados.',
 'Fluxo de visitas e notificações','0.5.0-rc.12','0.5.0-rc.13','A designar',date '2026-12-02');

create function public.gc_alertas_ausencias() returns jsonb
language sql stable security definer set search_path='' as $$
 with grupos as (
  select g.gc_id,g.nome,g.campus_id,c.fuso_iana from genesis_private.gcs g join public.campus c using(campus_id)
  join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
  where genesis_private.gc_competencia(g.gc_id)>0 and
   (exists(select 1 from genesis_private.gc_liderancas l
      where l.gc_id=g.gc_id and l.pessoa_id=u.pessoa_id and l.inicio<=statement_timestamp() and l.fim is null)
    or exists(select 1 from genesis_private.gc_estrutura_grupos h
      join genesis_private.gc_coordenacoes q on q.id=h.coordenacao
      where h.gc_id=g.gc_id and h.fim is null and q.fim is null and q.coordenador=u.pessoa_id))
 ), ultimos as (
  select g.gc_id,g.nome,g.campus_id,p.nome participante,last.dia,last.ausencias
  from grupos g join genesis_private.gc_participacoes v using(gc_id) join public.pessoas p using(pessoa_id)
  cross join lateral (
   select max(k.dia) dia,count(*) filter(where k.situacao='ausente') ausencias
   from (
    select coalesce(e.novo_horario::date,e.dia) dia,f.situacao
    from genesis_private.gc_frequencias f join genesis_private.gc_encontros_registros e using(encontro_id)
    where e.gc_id=g.gc_id and f.pessoa_id=p.pessoa_id and e.situacao='realizado'
     and e.dia>=(v.iniciada_em at time zone g.fuso_iana)::date and f.situacao<>'visitante'
    order by coalesce(e.novo_horario::date,e.dia) desc,e.dia desc limit 3
   ) k
  ) last where v.encerrada_em is null and last.ausencias=3
 )
 select coalesce(jsonb_agg(to_jsonb(u) order by u.dia desc,u.participante),'[]'::jsonb) from ultimos u
$$;
revoke all on function public.gc_alertas_ausencias() from public,anon,authenticated,service_role;
grant execute on function public.gc_alertas_ausencias() to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values('ausencias-consecutivas','Gestão de GCs','Líderes e coordenadores recebem alertas internos quando as três últimas frequências válidas foram ausências.',
 'Acompanhamento de participantes','0.5.0-rc.12','0.5.0-rc.13','A designar',date '2026-12-02');

-- Origem: 20261203132052_adendo10_cadastro_profissoes_trilha_rc14.sql
CREATE OR REPLACE FUNCTION public.enviar_autocadastro(op uuid, codigo_campus text, dados jsonb, sistema uuid, genesiano uuid, idioma_escolhido text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare uid uuid:=auth.uid(); cid uuid; pid uuid; nasc date; cfg jsonb; id uuid; email_confirmado text; anterior genesis_private.autocadastros%rowtype;
begin
  dados:=dados-'trilha';
  if uid is null or op is null or not exists(select 1 from auth.users u where u.id=uid and u.email_confirmed_at is not null) then
    raise exception 'Confirme seu e-mail para enviar' using errcode='42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(uid::text,7301));
  select campus_id into cid from public.campus where codigo=codigo_campus and ativo;
  select * into anterior from genesis_private.autocadastros where autor_auth_id=uid and operacao_id=op;
  if found then
    if anterior.campus_id is distinct from cid or anterior.termo_sistema is distinct from sistema
      or anterior.termo_genesiano is distinct from genesiano
      or (anterior.dados is not null and (anterior.dados-'trilha')<>dados) then
      raise exception 'Operação reutilizada com parâmetros diferentes' using errcode='22023';
    end if;
    return anterior.solicitacao_id;
  end if;
  cfg:=public.config_autocadastro(codigo_campus,idioma_escolhido);
  if cid is null or sistema is null or genesiano is not null
    or cfg#>>'{termos,sistema,termo_id}' is distinct from sistema::text then
    raise exception 'Autocadastro indisponível para este campus e idioma' using errcode='22023';
  end if;
  nasc:=genesis_private.validar_dados_pessoa(dados);
  if coalesce(dados->>'pais_residencia','') not in ('BR','AR','PY','OUTRO')
    or nullif(btrim(dados->>'cep'),'') is null
    or (dados->>'pais_residencia'='BR' and btrim(dados->>'cep') !~ '^[0-9]{5}-?[0-9]{3}$') then
    raise exception 'Informe o país e um CEP ou código postal válido' using errcode='22023';
  end if;
  if nasc>current_date-interval '18 years' then
    select pessoa_id into pid from genesis_private.usuarios where usuario_id=genesis_private.ator();
    if not genesis_private.responsavel_valido(pid,cid) then
      raise exception 'O responsável adulto precisa ter cadastro aprovado neste campus' using errcode='22023';
    end if;
  end if;
  select u.email into email_confirmado from auth.users u where u.id=uid;
  if nullif(btrim(dados->>'email_contato'),'') is null then
    raise exception 'Informe um e-mail de contato' using errcode='22023';
  end if;
  if nasc<=current_date-interval '18 years'
    and lower(btrim(dados->>'email_contato')) is distinct from lower(email_confirmado) then
    raise exception 'Use o e-mail confirmado da sua conta' using errcode='22023';
  end if;
  if nullif(btrim(dados->>'escolaridade'),'') is null
    or coalesce(dados->>'como_conheceu','') not in ('Convite de familiar','Convite de amigo','Grupo de Crescimento',
      'Instagram','Outras redes sociais','Evento da Gênesis','Passou em frente à igreja','Indicação de outra igreja','Outro motivo')
    or (dados->>'como_conheceu'='Outro motivo' and nullif(btrim(dados->>'origem_detalhe'),'') is null)
    or coalesce(dados->>'batismo_declarado','') not in ('Sim','Não') then
    raise exception 'Confira escolaridade, como conheceu a Gênesis e batismo' using errcode='22023';
  end if;
  if nullif(btrim(dados->>'whatsapp'),'') is not null
    and length(regexp_replace(dados->>'whatsapp','[^0-9]','','g')) not between 8 and 15 then
    raise exception 'Confira o número de WhatsApp informado' using errcode='22023';
  end if;
  if (select count(*) from genesis_private.autocadastros where autor_auth_id=uid
       and (estado='pendente' or enviado_em>statement_timestamp()-interval '1 day'))>=5 then
    raise exception 'Limite de solicitações atingido. Procure a secretaria do campus.' using errcode='22023';
  end if;
  if exists(select 1 from genesis_private.autocadastros a where a.autor_auth_id=uid and a.estado='pendente'
      and lower(btrim(a.dados->>'nome'))=lower(btrim(enviar_autocadastro.dados->>'nome')) and a.dados->>'nascimento'=enviar_autocadastro.dados->>'nascimento') then
    raise exception 'Já há uma solicitação em análise para esta pessoa' using errcode='23505';
  end if;
  insert into genesis_private.autocadastros(autor_auth_id,campus_id,operacao_id,dados,termo_sistema,termo_genesiano,responsavel_id)
    values(uid,cid,op,dados,sistema,genesiano,pid) returning solicitacao_id into id;
  return id;
end $function$;

CREATE OR REPLACE FUNCTION public.revisar_autocadastro(op uuid, solicitacao uuid, campus_alvo uuid, aprovar boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a genesis_private.autocadastros%rowtype; pid uuid; resposta uuid;
  cmd jsonb:=jsonb_build_array(solicitacao,campus_alvo,aprovar);
begin
  if not genesis_private.pessoas_admin(campus_alvo) or aprovar is null then raise exception 'Operação indisponível' using errcode='42501';end if;
  resposta:=genesis_private.iniciar('revisar_autocadastro',op,cmd);
  if resposta is not null then return resposta;end if;
  select * into a from genesis_private.autocadastros where solicitacao_id=solicitacao and campus_id=campus_alvo for update;
  if not found or a.estado<>'pendente' then raise exception 'Solicitação indisponível' using errcode='22023';end if;
  if aprovar then
    if a.autor_auth_id is null then raise exception 'Conta do solicitante indisponível' using errcode='22023';end if;
    if a.responsavel_id is null and exists(select 1 from genesis_private.usuarios where auth_user_id=a.autor_auth_id) then
      raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';
    end if;
    pid:=genesis_private.criar_pessoa_ficha(campus_alvo,a.dados-'trilha',a.responsavel_id);
    if a.responsavel_id is null then
      insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a.autor_auth_id,pid,true);
    end if;
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,
        forma,aceito_em,registrado_em,registrado_por_usuario_id)
      select pid,t,coalesce(a.responsavel_id,pid),case when a.responsavel_id is null then 'propria_pessoa' else 'responsavel_legal' end,
        'digital',a.enviado_em,clock_timestamp(),genesis_private.ator() from unnest(array[a.termo_sistema,a.termo_genesiano]) t where t is not null;
  end if;
  update genesis_private.autocadastros set estado=case when aprovar then 'aprovado' else 'recusado' end,
    dados=null,pessoa_id=pid,revisado_em=statement_timestamp() where solicitacao_id=solicitacao;
  perform genesis_private.auditar('revisar_autocadastro',op,cmd,'autocadastro',solicitacao,campus_alvo,null);
  return solicitacao;
end $function$;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('profissoes-pesquisaveis','Cadastro de Genesianos','Seleção facultativa, pesquisável e múltipla de profissões no cadastro.','Fluxo de cadastro','0.5.0-rc.13','0.5.0-rc.14','A designar',date '2026-12-03'),
 ('trilha-sem-autodeclaracao','Trilha do Genesiano','Autocadastro deixa de recolher e materializar autodeclaração de Trilha.','Fluxo de autocadastro e validação da Trilha','0.5.0-rc.13','0.5.0-rc.14','A designar',date '2026-12-03');

-- Origem: comunicacao.sql
create table genesis_private.comunicacao_equipe (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  papel text not null check (papel in ('lider', 'integrante')),
  inicio timestamptz not null default statement_timestamp(),
  fim timestamptz,
  check (fim is null or fim >= inicio)
);
create unique index comunicacao_equipe_aberta
  on genesis_private.comunicacao_equipe (campus_id, pessoa_id) where fim is null;

create table genesis_private.comunicacao_demandas (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  solicitante uuid not null references public.pessoas(pessoa_id),
  eixo_id uuid references public.eixos(eixo_id),
  titulo text not null check (char_length(btrim(titulo)) between 1 and 160),
  descricao text not null check (char_length(btrim(descricao)) between 1 and 4000),
  finalidade text not null check (char_length(btrim(finalidade)) between 1 and 500),
  tipo text not null check (char_length(btrim(tipo)) between 1 and 120),
  referencias text check (char_length(referencias) <= 1000),
  data_desejada date not null,
  prazo_acordado date,
  prioridade text check (prioridade in ('baixa', 'normal', 'alta')),
  situacao text not null default 'nova' check (situacao in (
    'nova', 'em_analise', 'aguardando_informacoes', 'prazo_em_negociacao',
    'em_producao', 'aguardando_aprovacao', 'aprovada', 'concluida', 'nao_atendida'
  )),
  criada_em timestamptz not null default statement_timestamp(),
  versao integer not null default 1 check (versao > 0)
);
create index comunicacao_demandas_campus on genesis_private.comunicacao_demandas(campus_id, criada_em desc);
create index comunicacao_demandas_solicitante on genesis_private.comunicacao_demandas(solicitante, campus_id, criada_em desc);

create table genesis_private.comunicacao_historico (
  demanda uuid not null references genesis_private.comunicacao_demandas(id),
  versao integer not null,
  autor uuid not null references public.pessoas(pessoa_id),
  situacao text not null,
  prioridade text,
  prazo_acordado date,
  observacao text check (char_length(observacao) <= 1000),
  registrada_em timestamptz not null default statement_timestamp(),
  primary key (demanda, versao)
);

create table genesis_private.comunicacao_atribuicoes (
  demanda uuid not null references genesis_private.comunicacao_demandas(id),
  pessoa uuid not null references public.pessoas(pessoa_id),
  inicio_versao integer not null,
  fim_versao integer,
  primary key (demanda, pessoa, inicio_versao),
  foreign key (demanda,inicio_versao) references genesis_private.comunicacao_historico(demanda,versao),
  foreign key (demanda,fim_versao) references genesis_private.comunicacao_historico(demanda,versao),
  check (fim_versao is null or fim_versao > inicio_versao)
);
create unique index comunicacao_atribuicoes_abertas on genesis_private.comunicacao_atribuicoes(demanda,pessoa)
  where fim_versao is null;
create index comunicacao_atribuicoes_pessoa on genesis_private.comunicacao_atribuicoes(pessoa,demanda)
  where fim_versao is null;

alter table genesis_private.comunicacao_equipe enable row level security;
alter table genesis_private.comunicacao_demandas enable row level security;
alter table genesis_private.comunicacao_historico enable row level security;
alter table genesis_private.comunicacao_atribuicoes enable row level security;
revoke all on genesis_private.comunicacao_equipe, genesis_private.comunicacao_demandas,
  genesis_private.comunicacao_historico, genesis_private.comunicacao_atribuicoes from public, anon, authenticated, service_role;

create function genesis_private.comunicacao_pessoa() returns uuid
language sql stable security definer set search_path='' as $$
  select u.pessoa_id from genesis_private.usuarios u
  join auth.sessions s on s.user_id=auth.uid() and s.id::text=auth.jwt()->>'session_id'
  where u.usuario_id=genesis_private.ator()
    and (s.not_after is null or s.not_after>statement_timestamp())
$$;

create function genesis_private.comunicacao_papel(campus uuid, pessoa uuid) returns text
language sql stable security definer set search_path='' as $$
  select e.papel from genesis_private.comunicacao_equipe e
  where e.campus_id=campus and e.pessoa_id=pessoa and e.fim is null
    and e.inicio<=statement_timestamp() and genesis_private.gc_genesiano(pessoa,campus)
$$;

create function genesis_private.comunicacao_eixos(campus uuid, pessoa uuid)
returns table(id uuid, nome text)
language sql stable security definer set search_path='' as $$
  select distinct a.eixo_id,a.nome
  from genesis_private.liderancas_eixo l
  join public.eixos a using(eixo_id)
  join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
  where l.pessoa_id=pessoa and l.inicio_em<=statement_timestamp()
    and (l.fim_em is null or l.fim_em>statement_timestamp())
    and v.campus_id=campus and v.pessoa_id=pessoa and v.inicio_em<=statement_timestamp()
    and v.fim_em is null and genesis_private.gc_genesiano(pessoa,campus)
$$;
revoke all on function genesis_private.comunicacao_pessoa(), genesis_private.comunicacao_papel(uuid,uuid),
  genesis_private.comunicacao_eixos(uuid,uuid) from public,anon,authenticated,service_role;

create or replace function genesis_private.sessao_elegivel_para_modo() returns uuid
language sql stable security definer set search_path='' as $$
 select s.id
 from auth.sessions s join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
 where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
   and coalesce(auth.jwt()->>'aal','') in ('aal1','aal2')
   and (s.not_after is null or s.not_after>statement_timestamp())
   and (
     exists(select 1 from genesis_private.atribuicoes_acesso a
       where a.usuario_id=u.usuario_id and a.inicio_em<=statement_timestamp() and a.revogado_em is null
       and (a.escopo='global' or exists(select 1 from public.campus c where c.ativo and c.campus_id=a.campus_id)))
     or exists(select 1 from genesis_private.liderancas_eixo l
       left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
       left join public.campus c on c.campus_id=v.campus_id
       where l.pessoa_id=u.pessoa_id and l.inicio_em<=statement_timestamp()
       and (l.fim_em is null or l.fim_em>statement_timestamp())
       and (l.vinculo_local_id is null or (c.ativo and v.pessoa_id=u.pessoa_id and v.inicio_em<=statement_timestamp()
         and (v.fim_em is null or v.fim_em>statement_timestamp()))))
     or exists(select 1 from genesis_private.gc_liderancas l join genesis_private.gcs g using(gc_id)
       where l.pessoa_id=u.pessoa_id and l.inicio<=statement_timestamp() and l.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,g.campus_id))
     or exists(select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes p on p.id=c.supervisao
       where c.coordenador=u.pessoa_id and c.inicio<=statement_timestamp() and c.fim is null and p.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,c.campus_id))
     or exists(select 1 from genesis_private.gc_supervisoes p
       where u.pessoa_id in (p.pastor,p.supervisor) and p.inicio<=statement_timestamp() and p.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,p.campus_id))
     or exists(select 1 from genesis_private.comunicacao_equipe e
       where e.pessoa_id=u.pessoa_id and e.papel='lider' and e.fim is null
       and e.inicio<=statement_timestamp() and genesis_private.gc_genesiano(u.pessoa_id,e.campus_id))
   )
$$;

create function public.comunicacao_contexto() returns jsonb
language sql stable security definer set search_path='' as $$
  with pessoa as (select genesis_private.comunicacao_pessoa() id)
  select coalesce(jsonb_agg(c.campus_id order by c.nome),'[]'::jsonb)
  from public.campus c cross join pessoa p
  where c.ativo and not genesis_private.modo_genesiano_ativo() and (
    genesis_private.permite('gestao',c.campus_id)
    or genesis_private.comunicacao_papel(c.campus_id,p.id)='lider'
    or exists(select 1 from genesis_private.comunicacao_eixos(c.campus_id,p.id))
  )
$$;

create function public.comunicacao_equipe_definir(op uuid,campus uuid,pessoa uuid,papel text) returns uuid
language plpgsql security definer set search_path='' as $$
declare ator uuid:=genesis_private.comunicacao_pessoa(); atual genesis_private.comunicacao_equipe;
  registro uuid; cmd jsonb:=jsonb_build_array(campus,pessoa,papel);
begin
  if not genesis_private.permite('gestao',campus) or ator is null or ator=pessoa then
    raise exception 'Nomeação indisponível' using errcode='42501';
  end if;
  if papel is null or papel not in ('lider','integrante','retirar') or not exists(
    select 1 from public.campus c where c.campus_id=campus and c.ativo
  ) or (papel<>'retirar' and not genesis_private.gc_genesiano(pessoa,campus)) then
    raise exception 'Confira o campus, o papel e o vínculo de Genesiano' using errcode='22023';
  end if;
  registro:=genesis_private.iniciar('comunicacao_equipe_definir',op,cmd);
  if registro is not null then return registro; end if;
  perform 1 from public.pessoas p where p.pessoa_id=pessoa for update;
  select e.* into atual from genesis_private.comunicacao_equipe e
    where e.campus_id=campus and e.pessoa_id=pessoa and e.fim is null;
  registro:=atual.id;
  if atual.papel is distinct from papel then
    update genesis_private.comunicacao_equipe e set fim=clock_timestamp() where e.id=atual.id;
    if papel<>'retirar' then
      insert into genesis_private.comunicacao_equipe(campus_id,pessoa_id,papel)
      values(campus,pessoa,papel) returning id into registro;
    end if;
  end if;
  if registro is null then raise exception 'A pessoa não tem atribuição ativa' using errcode='22023'; end if;
  perform genesis_private.auditar('comunicacao_equipe_definir',op,cmd,'comunicacao_equipe',registro,campus,null);
  return registro;
end;
$$;

create function public.comunicacao_abrir(op uuid,campus uuid,eixo uuid,titulo text,descricao text,finalidade text,
  tipo text,data_desejada date,referencias text) returns uuid
language plpgsql security definer set search_path='' as $$
declare pessoa uuid:=genesis_private.comunicacao_pessoa(); registro uuid;
  cmd jsonb:=jsonb_build_array(campus,eixo,btrim(titulo),btrim(descricao),btrim(finalidade),btrim(tipo),
    data_desejada,nullif(btrim(referencias),''));
begin
  if pessoa is null or genesis_private.modo_genesiano_ativo() or not (
    (eixo is null and coalesce(genesis_private.comunicacao_papel(campus,pessoa)='lider',false))
    or exists(select 1 from genesis_private.comunicacao_eixos(campus,pessoa) e where e.id=eixo)
  ) then raise exception 'Solicitação restrita à liderança competente' using errcode='42501'; end if;
  registro:=genesis_private.iniciar('comunicacao_abrir',op,cmd);
  if registro is not null then return registro; end if;
  insert into genesis_private.comunicacao_demandas(
    campus_id,solicitante,eixo_id,titulo,descricao,finalidade,tipo,data_desejada,referencias)
  values(campus,pessoa,eixo,btrim(titulo),btrim(descricao),btrim(finalidade),btrim(tipo),
    data_desejada,nullif(btrim(referencias),'')) returning id into registro;
  insert into genesis_private.comunicacao_historico(demanda,versao,autor,situacao)
  values(registro,1,pessoa,'nova');
  perform genesis_private.auditar('comunicacao_abrir',op,cmd,'comunicacao_demanda',registro,campus,null);
  return registro;
end;
$$;

create function public.comunicacao_triar(op uuid,demanda uuid,versao integer,situacao text,prioridade text,
  prazo date,observacao text,responsaveis uuid[]) returns uuid
language plpgsql security definer set search_path='' as $$
declare pessoa uuid:=genesis_private.comunicacao_pessoa(); anterior genesis_private.comunicacao_demandas;
  alvo uuid; seguinte integer; equipe uuid[]; cmd jsonb;
begin
  select d.* into anterior from genesis_private.comunicacao_demandas d where d.id=demanda;
  if anterior.id is null or genesis_private.modo_genesiano_ativo()
    or genesis_private.comunicacao_papel(anterior.campus_id,pessoa) is distinct from 'lider' then
    raise exception 'Triagem indisponível' using errcode='42501';
  end if;
  select coalesce(array_agg(distinct p order by p),'{}') into equipe from unnest(responsaveis) p;
  cmd:=jsonb_build_array(demanda,versao,situacao,prioridade,prazo,nullif(btrim(observacao),''),equipe);
  alvo:=genesis_private.iniciar('comunicacao_triar',op,cmd);
  if alvo is not null then return alvo; end if;
  select d.* into strict anterior from genesis_private.comunicacao_demandas d where d.id=demanda for update;
  if anterior.versao is distinct from versao then
    raise exception 'Outra pessoa atualizou a demanda. Atualize a fila e tente novamente.' using errcode='40001';
  end if;
  if situacao is null or situacao not in (
    'nova','em_analise','aguardando_informacoes','prazo_em_negociacao','em_producao',
    'aguardando_aprovacao','aprovada','concluida','nao_atendida'
  ) or (situacao='nova' and anterior.situacao<>'nova') or (situacao='concluida' and anterior.situacao not in ('aprovada','concluida')) then
    raise exception 'Confira a situação. A conclusão requer aprovação técnica.' using errcode='22023';
  end if;
  if exists(select 1 from unnest(equipe) p
    where genesis_private.comunicacao_papel(anterior.campus_id,p) is null) then
    raise exception 'Responsáveis devem pertencer à equipe ativa da Comunicação deste campus' using errcode='22023';
  end if;
  seguinte:=anterior.versao+1;
  update genesis_private.comunicacao_demandas d set situacao=comunicacao_triar.situacao,
    prioridade=comunicacao_triar.prioridade,prazo_acordado=prazo,versao=seguinte where d.id=demanda;
  insert into genesis_private.comunicacao_historico(demanda,versao,autor,situacao,prioridade,prazo_acordado,observacao)
    values(demanda,seguinte,pessoa,situacao,prioridade,prazo,nullif(btrim(observacao),''));
  update genesis_private.comunicacao_atribuicoes a set fim_versao=seguinte
    where a.demanda=comunicacao_triar.demanda and a.fim_versao is null and not (a.pessoa=any(equipe));
  insert into genesis_private.comunicacao_atribuicoes(demanda,pessoa,inicio_versao)
    select comunicacao_triar.demanda,p,seguinte from unnest(equipe) p
    where not exists(select 1 from genesis_private.comunicacao_atribuicoes a
      where a.demanda=comunicacao_triar.demanda and a.pessoa=p and a.fim_versao is null);
  perform genesis_private.auditar('comunicacao_triar',op,cmd,'comunicacao_demanda',demanda,anterior.campus_id,null);
  return demanda;
end;
$$;

create function public.comunicacao_painel(campus uuid, antes timestamptz default null, anterior_id uuid default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare pessoa uuid:=genesis_private.comunicacao_pessoa(); lider boolean; gestao boolean; eixos jsonb;
begin
  if pessoa is null or campus is null or not exists(select 1 from public.campus c where c.ativo and c.campus_id=campus)
    or genesis_private.modo_genesiano_ativo() then
    raise exception 'Painel indisponível' using errcode='42501';
  end if;
  lider:=coalesce(genesis_private.comunicacao_papel(campus,pessoa)='lider',false);
  gestao:=genesis_private.permite('gestao',campus);
  select coalesce(jsonb_agg(to_jsonb(e) order by e.nome),'[]'::jsonb)
    into eixos from genesis_private.comunicacao_eixos(campus,pessoa) e;
  if not (lider or gestao or jsonb_array_length(eixos)>0) then
    raise exception 'Painel indisponível' using errcode='42501';
  end if;
  return jsonb_build_object('lider',lider,'gestao',gestao,'eixos',eixos,
    'equipe',case when lider or gestao then (
      select coalesce(jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome,'papel',e.papel) order by p.nome),'[]')
      from genesis_private.comunicacao_equipe e join public.pessoas p using(pessoa_id)
      where e.campus_id=campus and e.fim is null and genesis_private.gc_genesiano(p.pessoa_id,campus)
    ) else '[]' end,
    'demandas',(
      select coalesce(jsonb_agg(to_jsonb(d) || jsonb_build_object('solicitante_nome',p.nome,
        'responsaveis',case when lider then (
          select coalesce(jsonb_agg(a.pessoa order by a.pessoa),'[]') from genesis_private.comunicacao_atribuicoes a
          where a.demanda=d.id and a.fim_versao is null
        ) else '[]' end,
        'historico',(
          select jsonb_agg(jsonb_build_object('versao',h.versao,'situacao',h.situacao,'data',h.registrada_em,
            'observacao',case when lider then h.observacao end) order by h.versao desc)
          from genesis_private.comunicacao_historico h where h.demanda=d.id
        )) order by d.criada_em desc,d.id desc),'[]')
      from (
        select * from genesis_private.comunicacao_demandas r
        where r.campus_id=campus and (lider or r.solicitante=pessoa)
          and (antes is null or (r.criada_em,r.id)<(antes,anterior_id))
        order by r.criada_em desc,r.id desc limit 50
      ) d join public.pessoas p on p.pessoa_id=d.solicitante
    )
  );
end;
$$;

create function public.comunicacao_minhas_atribuicoes() returns jsonb
language sql stable security definer set search_path='' as $$
  select coalesce(jsonb_agg(to_jsonb(r) order by r.atribuida_em desc),'[]')
  from (
    select d.id,d.titulo,d.descricao,d.finalidade,d.tipo,d.situacao,d.prazo_acordado,
      c.nome congregacao,h.registrada_em atribuida_em
    from genesis_private.comunicacao_atribuicoes a
    join genesis_private.comunicacao_demandas d on d.id=a.demanda
    join genesis_private.comunicacao_historico h on h.demanda=a.demanda and h.versao=a.inicio_versao
    join public.campus c using(campus_id)
    where a.pessoa=genesis_private.comunicacao_pessoa() and a.fim_versao is null
      and genesis_private.comunicacao_papel(d.campus_id,a.pessoa) is not null
      and d.situacao not in ('concluida','nao_atendida')
    order by h.registrada_em desc,d.id desc limit 50
  ) r
$$;

revoke all on function public.comunicacao_contexto(),public.comunicacao_equipe_definir(uuid,uuid,uuid,text),
  public.comunicacao_abrir(uuid,uuid,uuid,text,text,text,text,date,text),
  public.comunicacao_triar(uuid,uuid,integer,text,text,date,text,uuid[]),
  public.comunicacao_painel(uuid,timestamptz,uuid),public.comunicacao_minhas_atribuicoes() from public,anon,authenticated,service_role;
grant execute on function public.comunicacao_contexto(),public.comunicacao_equipe_definir(uuid,uuid,uuid,text),
  public.comunicacao_abrir(uuid,uuid,uuid,text,text,text,text,date,text),
  public.comunicacao_triar(uuid,uuid,integer,text,text,date,text,uuid[]),
  public.comunicacao_painel(uuid,timestamptz,uuid),public.comunicacao_minhas_atribuicoes() to authenticated;

insert into genesis_private.impactos_processos
  (regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values ('comunicacao-demandas','Comunicação','Abertura, triagem, atribuições e histórico da Central de demandas.',
  'Adendo 11 — Central de demandas','0.5.0-rc.14','0.5.0-rc.15','A designar',date '2026-12-03');

-- Origem: comunicacao-rc16.sql
alter table genesis_private.comunicacao_historico
  add column mensagem_solicitante text check (char_length(mensagem_solicitante) between 1 and 1500);

create function public.comunicacao_complementos(op uuid, demanda uuid, versao integer, mensagem text) returns uuid
language plpgsql security definer set search_path='' as $$
declare pessoa uuid:=genesis_private.comunicacao_pessoa();
  pedido genesis_private.comunicacao_demandas;
  resposta uuid;
  lider boolean;
  proxima_situacao text;
  comando jsonb:=jsonb_build_array(demanda,versao,btrim(mensagem));
begin
  select d.* into pedido from genesis_private.comunicacao_demandas d where d.id=demanda;
  lider:=coalesce(genesis_private.comunicacao_papel(pedido.campus_id,pessoa)='lider',false);
  if pedido.id is null or pessoa is null or genesis_private.modo_genesiano_ativo() or not (
    lider or (pedido.solicitante=pessoa and exists(
      select 1 from genesis_private.comunicacao_eixos(pedido.campus_id,pessoa) e where e.id=pedido.eixo_id
    ))
  ) then raise exception 'Complemento indisponível para esta sessão' using errcode='42501'; end if;
  resposta:=genesis_private.iniciar('comunicacao_complementos',op,comando);
  if resposta is not null then return resposta; end if;
  select d.* into strict pedido from genesis_private.comunicacao_demandas d where d.id=demanda for update;
  if pedido.versao is distinct from versao then
    raise exception 'Outra pessoa atualizou a demanda. Atualize a fila e tente novamente.' using errcode='40001';
  end if;
  if mensagem is null or char_length(btrim(mensagem)) not between 1 and 1500 then
    raise exception 'Informe a mensagem de complemento' using errcode='22023';
  end if;
  if pedido.situacao in ('concluida','nao_atendida','aprovada') or
    (not lider and pedido.situacao<>'aguardando_informacoes') then
    raise exception 'A situação atual não permite registrar complemento' using errcode='22023';
  end if;

  proxima_situacao:=case when lider then 'aguardando_informacoes' else 'em_analise' end;
  update genesis_private.comunicacao_demandas d
    set situacao=proxima_situacao,versao=pedido.versao+1 where d.id=demanda;
  insert into genesis_private.comunicacao_historico(
    demanda,versao,autor,situacao,prioridade,prazo_acordado,mensagem_solicitante)
  values(demanda,pedido.versao+1,pessoa,proxima_situacao,pedido.prioridade,pedido.prazo_acordado,btrim(mensagem));
  perform genesis_private.auditar('comunicacao_complementos',op,comando,'comunicacao_demanda',demanda,pedido.campus_id,null);
  return demanda;
end;
$$;

create function public.comunicacao_indicadores(campus uuid, de date, ate date,
  origem text default null, pessoa_alvo uuid default null, tipo_servico text default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare pessoa uuid:=genesis_private.comunicacao_pessoa();
  fuso text;
  lider boolean;
  autorizada boolean;
  hoje date;
  resultado jsonb;
begin
  select c.fuso_iana into fuso from public.campus c where c.ativo and c.campus_id=campus;
  lider:=coalesce(genesis_private.comunicacao_papel(campus,pessoa)='lider',false);
  autorizada:=lider or exists(select 1 from genesis_private.comunicacao_eixos(campus,pessoa));
  if pessoa is null or fuso is null or not autorizada or genesis_private.modo_genesiano_ativo() then
    raise exception 'Indicadores indisponíveis para esta sessão' using errcode='42501';
  end if;
  if de is null or ate is null or ate<de or ate-de>366 then
    raise exception 'Selecione um intervalo de até 366 dias' using errcode='22023';
  end if;
  hoje:=(statement_timestamp() at time zone fuso)::date;
  with periodo as materialized (
    select d.id,d.solicitante,d.eixo_id,d.tipo,d.situacao,d.criada_em,d.prazo_acordado,
      coalesce(e.nome,'Comunicação · interna') origem_nome,
      coalesce(d.eixo_id::text,'interna') origem_id
    from genesis_private.comunicacao_demandas d
    left join public.eixos e on e.eixo_id=d.eixo_id
    where d.campus_id=campus and (lider or d.solicitante=pessoa)
      and d.criada_em>=(de::timestamp at time zone fuso)
      and d.criada_em<((ate+1)::timestamp at time zone fuso)
  ), filtradas as materialized (
    select p.* from periodo p where (origem is null or p.origem_id=origem)
      and (pessoa_alvo is null or p.solicitante=pessoa_alvo)
      and (tipo_servico is null or p.tipo=tipo_servico)
  ), concluidas as (
    select extract(epoch from (fim.data-d.criada_em))/3600 horas
    from filtradas d cross join lateral (
      select h.registrada_em data from genesis_private.comunicacao_historico h
      where h.demanda=d.id and h.situacao='concluida'
      order by h.versao desc limit 1
    ) fim where d.situacao='concluida'
  ), totais as (
    select count(*) registradas, count(*) filter(where situacao='concluida') atendidas,
      count(*) filter(where situacao='nao_atendida') nao_atendidas,
      count(*) filter(where situacao not in ('concluida','nao_atendida')) pendentes,
      count(*) filter(where situacao not in ('concluida','nao_atendida') and prazo_acordado<hoje) atrasadas
    from filtradas
  ), origens as (
    select origem_id id,origem_nome nome,count(*) total from filtradas group by origem_id,origem_nome
  ), solicitantes as (
    select p.pessoa_id id,p.nome,count(*) total from filtradas d
      join public.pessoas p on p.pessoa_id=d.solicitante group by p.pessoa_id,p.nome
  ), tipos as (
    select tipo nome,count(*) total from filtradas group by tipo
  ), carga as (
    select p.nome,count(*) total from filtradas d
    join genesis_private.comunicacao_atribuicoes a on a.demanda=d.id and a.fim_versao is null
    join public.pessoas p on p.pessoa_id=a.pessoa
    where lider and d.situacao not in ('concluida','nao_atendida')
      and genesis_private.comunicacao_papel(campus,p.pessoa_id) is not null
    group by p.pessoa_id,p.nome
  )
  select jsonb_build_object('totais',to_jsonb(t),'horas_medias',(select round(avg(horas),1) from concluidas),
    'origens',coalesce((select jsonb_agg(to_jsonb(o) order by o.total desc,o.nome) from origens o),'[]'),
    'solicitantes',coalesce((select jsonb_agg(to_jsonb(s) order by s.total desc,s.nome) from solicitantes s),'[]'),
    'tipos',coalesce((select jsonb_agg(to_jsonb(ti) order by ti.total desc,ti.nome) from tipos ti),'[]'),
    'carga',coalesce((select jsonb_agg(to_jsonb(c) order by c.total desc,c.nome) from carga c),'[]'),
    'filtros',jsonb_build_object(
      'origens',coalesce((select jsonb_agg(to_jsonb(x) order by x.nome) from (
        select distinct origem_id id,origem_nome nome from periodo
      ) x),'[]'),
      'solicitantes',coalesce((select jsonb_agg(to_jsonb(x) order by x.nome) from (
        select distinct p.pessoa_id id,p.nome from periodo d join public.pessoas p on p.pessoa_id=d.solicitante
      ) x),'[]'),
      'tipos',coalesce((select jsonb_agg(x.tipo order by x.tipo) from (select distinct tipo from periodo) x),'[]')
    )
  ) into resultado from totais t;
  return resultado;
end;
$$;

create or replace function public.comunicacao_painel(campus uuid, antes timestamptz default null, anterior_id uuid default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare pessoa uuid:=genesis_private.comunicacao_pessoa(); lider boolean; gestao boolean; eixos jsonb;
begin
  if pessoa is null or campus is null or not exists(select 1 from public.campus c where c.ativo and c.campus_id=campus)
    or genesis_private.modo_genesiano_ativo() then
    raise exception 'Painel indisponível' using errcode='42501';
  end if;
  lider:=coalesce(genesis_private.comunicacao_papel(campus,pessoa)='lider',false);
  gestao:=genesis_private.permite('gestao',campus);
  select coalesce(jsonb_agg(to_jsonb(e) order by e.nome),'[]'::jsonb)
    into eixos from genesis_private.comunicacao_eixos(campus,pessoa) e;
  if not (lider or gestao or jsonb_array_length(eixos)>0) then
    raise exception 'Painel indisponível' using errcode='42501';
  end if;
  return jsonb_build_object('lider',lider,'gestao',gestao,'eixos',eixos,'pessoa',pessoa,
    'hoje',(select (statement_timestamp() at time zone c.fuso_iana)::date from public.campus c where c.campus_id=campus),
    'equipe',case when lider or gestao then (
      select coalesce(jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome,'papel',e.papel) order by p.nome),'[]')
      from genesis_private.comunicacao_equipe e join public.pessoas p using(pessoa_id)
      where e.campus_id=campus and e.fim is null and genesis_private.gc_genesiano(p.pessoa_id,campus)
    ) else '[]' end,
    'demandas',(
      select coalesce(jsonb_agg(to_jsonb(d) || jsonb_build_object('solicitante_nome',p.nome,
        'responsaveis',case when lider then (
          select coalesce(jsonb_agg(a.pessoa order by a.pessoa),'[]') from genesis_private.comunicacao_atribuicoes a
          where a.demanda=d.id and a.fim_versao is null
        ) else '[]' end,
        'historico',(
          select jsonb_agg(jsonb_build_object('versao',h.versao,'situacao',h.situacao,'data',h.registrada_em,
            'observacao',case when lider then h.observacao end,
            'mensagem_solicitante',h.mensagem_solicitante,
            'autor_nome',case when lider or h.mensagem_solicitante is not null then
              (select a.nome from public.pessoas a where a.pessoa_id=h.autor) end) order by h.versao desc)
          from genesis_private.comunicacao_historico h where h.demanda=d.id
        )) order by d.criada_em desc,d.id desc),'[]')
      from (
        select * from genesis_private.comunicacao_demandas r
        where r.campus_id=campus and (lider or r.solicitante=pessoa)
          and (antes is null or (r.criada_em,r.id)<(antes,anterior_id))
        order by r.criada_em desc,r.id desc limit 50
      ) d join public.pessoas p on p.pessoa_id=d.solicitante
    )
  );
end;
$$;

revoke all on function public.comunicacao_complementos(uuid,uuid,integer,text),
  public.comunicacao_indicadores(uuid,date,date,text,uuid,text) from public,anon,authenticated,service_role;
grant execute on function public.comunicacao_complementos(uuid,uuid,integer,text),
  public.comunicacao_indicadores(uuid,date,date,text,uuid,text) to authenticated;

insert into genesis_private.impactos_processos
  (regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values ('comunicacao-complementos-indicadores','Comunicação',
  'Diálogo de complementos com a liderança solicitante e painel de indicadores por campus.',
  'Adendo 11 — Central de demandas e indicadores','0.5.0-rc.15','0.5.0-rc.16','A designar',date '2026-12-03');

-- Origem: nucleos.sql
create table genesis_private.kids_nucleos (
  nucleo_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  nome text not null check (char_length(btrim(nome)) between 1 and 80),
  idade_minima smallint not null check (idade_minima between 0 and 17),
  idade_maxima smallint not null check (idade_maxima between idade_minima and 17),
  limite_por_ministro smallint check (limite_por_ministro > 0),
  ativo boolean not null default true,
  versao integer not null default 1 check (versao > 0)
);
create unique index kids_nucleos_nome on genesis_private.kids_nucleos(campus_id,lower(nome));
alter table genesis_private.kids_nucleos enable row level security;
revoke all on genesis_private.kids_nucleos from public,anon,authenticated,service_role;

create function public.kids_nucleos(campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
  if campus is null or not genesis_private.permite('gestao',campus) then
    raise exception 'Configuração de núcleos indisponível para este campus' using errcode='42501';
  end if;
  return (
    select coalesce(jsonb_agg(to_jsonb(n) - 'campus_id' order by n.idade_minima,n.nome),'[]')
    from genesis_private.kids_nucleos n where n.campus_id=campus
  );
end;
$$;

create function public.kids_salvar_nucleo(op uuid,campus uuid,alvo uuid,versao_esperada integer,
  nome text,idade_minima integer,idade_maxima integer,limite_por_ministro integer,ativo boolean)
returns uuid language plpgsql security definer set search_path='' as $$
declare registro uuid;
  nome_limpo text:=btrim(nome);
  cmd jsonb:=jsonb_build_array(campus,alvo,versao_esperada,nome_limpo,idade_minima,idade_maxima,limite_por_ministro,ativo);
begin
  if campus is null or not genesis_private.permite('gestao',campus) then
    raise exception 'Configuração de núcleos indisponível para este campus' using errcode='42501';
  end if;
  if nome_limpo is null or char_length(nome_limpo) not between 1 and 80
    or idade_minima is null or idade_maxima is null or idade_minima not between 0 and 17
    or idade_maxima not between idade_minima and 17 or ativo is null
    or (limite_por_ministro is not null and limite_por_ministro not between 1 and 32767)
    or ((alvo is null)<>(versao_esperada is null)) then
    raise exception 'Confira nome, faixa etária e limite do núcleo' using errcode='22023';
  end if;
  registro:=genesis_private.iniciar('kids_salvar_nucleo',op,cmd);
  if registro is not null then return registro; end if;

  -- Serializa validação de faixas e edição dentro do mesmo campus.
  perform 1 from public.campus c where c.campus_id=campus and c.ativo for update;
  if not found or not genesis_private.permite('gestao',campus) then
    raise exception 'Configuração de núcleos indisponível para este campus' using errcode='42501';
  end if;
  if alvo is not null and not exists(
    select 1 from genesis_private.kids_nucleos n where n.nucleo_id=alvo and n.campus_id=campus
  ) then raise exception 'Núcleo indisponível para este campus' using errcode='42501'; end if;
  if ativo and exists(
    select 1 from genesis_private.kids_nucleos n
    where n.campus_id=campus and n.ativo and n.nucleo_id is distinct from alvo
      and n.idade_minima<=kids_salvar_nucleo.idade_maxima
      and n.idade_maxima>=kids_salvar_nucleo.idade_minima
  ) then raise exception 'A faixa etária coincide com a de outro núcleo ativo' using errcode='23514'; end if;

  if alvo is null then
    insert into genesis_private.kids_nucleos(campus_id,nome,idade_minima,idade_maxima,limite_por_ministro,ativo)
    values(campus,nome_limpo,idade_minima,idade_maxima,limite_por_ministro,ativo) returning nucleo_id into registro;
  else
    update genesis_private.kids_nucleos n
    set nome=nome_limpo,idade_minima=kids_salvar_nucleo.idade_minima,idade_maxima=kids_salvar_nucleo.idade_maxima,
        limite_por_ministro=kids_salvar_nucleo.limite_por_ministro,ativo=kids_salvar_nucleo.ativo,versao=n.versao+1
    where n.nucleo_id=alvo and n.campus_id=campus and n.versao=versao_esperada returning n.nucleo_id into registro;
    if not found then raise exception 'O núcleo foi atualizado. Reabra a configuração.' using errcode='40001'; end if;
  end if;
  perform genesis_private.auditar('kids_salvar_nucleo',op,cmd,'kids_nucleo',registro,campus,null);
  return registro;
end;
$$;

revoke all on function public.kids_nucleos(uuid),
  public.kids_salvar_nucleo(uuid,uuid,uuid,integer,text,integer,integer,integer,boolean)
  from public,anon,authenticated,service_role;
grant execute on function public.kids_nucleos(uuid),
  public.kids_salvar_nucleo(uuid,uuid,uuid,integer,text,integer,integer,integer,boolean) to authenticated;

insert into genesis_private.impactos_processos
  (regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values ('kids-configurar-nucleos','Legacy Kids','Configuração auditada de faixas etárias e limites por ministro, por campus.',
  'Adendo 11 — complemento Legacy Kids','0.5.0-rc.16','0.5.0-rc.17','A designar',date '2026-12-03');

notify pgrst, 'reload schema';