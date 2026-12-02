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
