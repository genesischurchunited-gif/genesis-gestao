-- A16-16: uma ocorrência da Agenda por mutirão; inscrições e presença privadas.
create table genesis_private.zeladoria_mutiroes (
  atividade_id uuid primary key references genesis_private.agenda_atividades,
  espacos uuid[] not null check (cardinality(espacos) > 0)
);

create table genesis_private.zeladoria_mutirao_inscricoes (
  atividade_id uuid not null references genesis_private.zeladoria_mutiroes,
  pessoa_id uuid not null references public.pessoas,
  inscrito_em timestamptz not null default clock_timestamp(),
  presente_em timestamptz,
  presente_por uuid references genesis_private.usuarios,
  primary key (atividade_id, pessoa_id)
);
create index zeladoria_mutirao_inscricoes_pessoa on genesis_private.zeladoria_mutirao_inscricoes(pessoa_id);

alter table genesis_private.zeladoria_mutiroes enable row level security;
alter table genesis_private.zeladoria_mutirao_inscricoes enable row level security;
revoke all on genesis_private.zeladoria_mutiroes, genesis_private.zeladoria_mutirao_inscricoes from public, anon, authenticated;

create function genesis_private.zeladoria_mutirao_conflito(alvo uuid, pessoa uuid, faixa tstzrange) returns boolean
language sql stable set search_path = '' as $$
  select exists (
    select 1 from genesis_private.zeladoria_mutirao_inscricoes i
    join genesis_private.agenda_atividades a using (atividade_id)
    where i.pessoa_id = pessoa and i.atividade_id <> alvo and a.estado <> 'cancelada'
      and faixa && tstzrange(a.inicio_local at time zone a.fuso, a.fim_local at time zone a.fuso, '[)')
  ) or exists (
    select 1 from genesis_private.escala_designacoes d
    where d.pessoa_id = pessoa and d.removida_em is null and d.resposta is distinct from 'recusada'
      and faixa && tstzrange(d.inicio_utc, greatest(d.fim_utc, d.inicio_utc + interval '1 second'), '[)')
  ) or exists (
    select 1 from genesis_private.zeladoria_limpeza_membros m
    join public.campus c on c.campus_id = m.campus_id
    cross join lateral genesis_private.zeladoria_limpeza_ocorrencias(m.campus_id,
      (lower(faixa) at time zone c.fuso_iana)::date - 1, (upper(faixa) at time zone c.fuso_iana)::date) o
    where m.pessoa_id = pessoa and m.equipe_id = o.equipe_id and not o.cancelada
      and tstzrange(m.inicio_em, m.fim_em, '[)') @> (o.inicio at time zone c.fuso_iana)
      and faixa && tstzrange(o.inicio at time zone c.fuso_iana, o.fim at time zone c.fuso_iana, '[)')
  )
$$;

-- Alterações de mutirão passam pela Zeladoria para preservar inscrições e validação de conflitos.
create function genesis_private.zeladoria_mutirao_proteger_revisao() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from genesis_private.zeladoria_mutiroes m where m.atividade_id = new.atividade_id) then
    raise exception 'Edite este mutirão na Zeladoria.' using errcode = '22023';
  end if;
  return new;
end
$$;
create trigger zeladoria_mutirao_proteger_revisao before insert on genesis_private.agenda_revisoes_ocorrencia
for each row execute function genesis_private.zeladoria_mutirao_proteger_revisao();

create function public.zeladoria_mutirao_salvar(op uuid, campus uuid, alvo uuid, nome text,
  inicio timestamp, fim timestamp, locais uuid[], cancelar boolean default false) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  a genesis_private.agenda_atividades%rowtype;
  fuso_campus text;
  nome_limpo text := btrim(coalesce(nome, ''));
  tipo uuid;
  faixa tstzrange;
  locais_texto text;
  anterior uuid;
  cmd jsonb := jsonb_build_array(campus, alvo, nome, inicio, fim, locais, cancelar);
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  anterior := genesis_private.iniciar('zeladoria_mutirao_salvar', op, cmd);
  if anterior is not null then return anterior; end if;
  perform pg_advisory_xact_lock(hashtextextended('zeladoria-mutiroes', 0));
  if alvo is not null then
    select x.* into a from genesis_private.agenda_atividades x
      join genesis_private.zeladoria_mutiroes m using (atividade_id)
      where x.atividade_id = alvo and x.campus_id = campus for update of x;
    if not found or a.estado = 'cancelada' or (a.inicio_local at time zone a.fuso) <= clock_timestamp() then
      raise exception 'Mutirão indisponível para edição neste campus.' using errcode = '22023';
    end if;
  end if;
  if cancelar is true then
    if alvo is null then raise exception 'Informe o mutirão.' using errcode = '22023'; end if;
    update genesis_private.agenda_atividades x set estado = 'cancelada' where x.atividade_id = alvo;
  else
    select c.fuso_iana into strict fuso_campus from public.campus c where c.campus_id = campus;
    if char_length(nome_limpo) not between 3 and 140 or inicio is null or fim is null or fim <= inicio
      or fim - inicio > interval '24 hours' or (inicio at time zone fuso_campus) <= clock_timestamp()
      or (inicio at time zone fuso_campus) at time zone fuso_campus <> inicio
      or (fim at time zone fuso_campus) at time zone fuso_campus <> fim
      or coalesce(cardinality(locais),0) = 0 then
      raise exception 'Informe nome, horário futuro válido e locais do mutirão.' using errcode = '22023';
    end if;
    if exists (select 1 from unnest(locais) l where not exists (
      select 1 from genesis_private.igrejas_espacos e where e.espaco_id = l and e.campus_id = campus and e.ativo
    )) then raise exception 'Selecione ambientes ativos do campus.' using errcode = '22023'; end if;
    locais := array(select distinct l from unnest(locais) l order by l);
    faixa := tstzrange(inicio at time zone fuso_campus, fim at time zone fuso_campus, '[)');
    if exists (
      select 1 from genesis_private.zeladoria_mutiroes m join genesis_private.agenda_atividades x using (atividade_id)
      where x.atividade_id is distinct from alvo and x.campus_id = campus and x.estado <> 'cancelada'
        and m.espacos && locais and faixa && tstzrange(x.inicio_local at time zone x.fuso, x.fim_local at time zone x.fuso, '[)')
    ) or exists (
      select 1 from genesis_private.agenda_reservas r where r.campus_id = campus and r.espaco_id = any(locais)
        and r.liberado_em is null and r.periodo && faixa
    ) then raise exception 'Há conflito de horário em um dos ambientes.' using errcode = '22023'; end if;
    if exists (select 1 from genesis_private.zeladoria_suspensoes x
      where x.campus_id = campus and x.espaco_id = any(locais) and x.liberado_em is null and x.periodo && faixa
    ) then raise exception 'Um dos ambientes está suspenso neste horário.' using errcode = '22023'; end if;
    if alvo is not null and exists (
      select 1 from genesis_private.zeladoria_mutirao_inscricoes i where i.atividade_id = alvo
        and genesis_private.zeladoria_mutirao_conflito(alvo, i.pessoa_id, faixa)
    ) then raise exception 'O novo horário conflita com um compromisso de participante.' using errcode = '22023'; end if;
    select left('Locais: ' || string_agg(e.nome, ', ' order by e.nome),1500) into locais_texto
      from genesis_private.igrejas_espacos e where e.espaco_id = any(locais);
    if alvo is null then
      insert into genesis_private.agenda_tipos(campus_id, referencia, nome, ativo)
        values(campus, 'zeladoria_mutirao', 'Mutirão da Zeladoria', false)
        on conflict (campus_id, referencia) do nothing;
      select t.tipo_id into tipo from genesis_private.agenda_tipos t where t.campus_id = campus and t.referencia = 'zeladoria_mutirao';
      insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,estado,visibilidade,autor)
        values(campus,tipo,nome_limpo,locais_texto,'presencial',inicio,fim,fuso_campus,'unica',1,'confirmada','campus',genesis_private.ator())
        returning atividade_id into alvo;
      insert into genesis_private.zeladoria_mutiroes values(alvo,locais);
    else
      update genesis_private.agenda_atividades x set titulo = nome_limpo,
        descricao = locais_texto, inicio_local = inicio, fim_local = fim where x.atividade_id = alvo;
      update genesis_private.zeladoria_mutiroes m set espacos = locais where m.atividade_id = alvo;
    end if;
  end if;
  perform genesis_private.auditar('zeladoria_mutirao_salvar',op,cmd,'zeladoria_mutirao',alvo,campus,null);
  return alvo;
end
$$;

create function genesis_private.zeladoria_mutirao_item(alvo uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object('id',a.atividade_id,'campus',c.nome,'nome',a.titulo,'inicio',a.inicio_local,'fim',a.fim_local,
    'cancelado',a.estado = 'cancelada','futuro',(a.inicio_local at time zone a.fuso) > statement_timestamp(),
    'espacos',m.espacos,'locais',(select string_agg(e.nome, ', ' order by e.nome)
      from genesis_private.igrejas_espacos e where e.espaco_id = any(m.espacos)))
  from genesis_private.zeladoria_mutiroes m join genesis_private.agenda_atividades a using (atividade_id)
  join public.campus c using (campus_id) where a.atividade_id = alvo
$$;

create function public.zeladoria_mutirao_pessoal(alvo uuid default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare eu uuid := genesis_private.curso_pessoa();
begin
  if eu is null or not genesis_private.modo_genesiano_ativo() then
    raise exception 'Entre no Modo Genesiano para acessar o mutirão.' using errcode = '42501';
  end if;
  return coalesce((select jsonb_agg(genesis_private.zeladoria_mutirao_item(a.atividade_id) ||
      jsonb_build_object('inscrito',i.pessoa_id is not null,'presente',i.presente_em is not null)
      order by a.inicio_local desc)
    from genesis_private.zeladoria_mutiroes m join genesis_private.agenda_atividades a using (atividade_id)
    left join genesis_private.zeladoria_mutirao_inscricoes i on i.atividade_id = m.atividade_id and i.pessoa_id = eu
    where (i.pessoa_id is not null and alvo is null)
       or (a.atividade_id = alvo and (i.pessoa_id is not null or genesis_private.gc_genesiano(eu,a.campus_id)))), '[]');
end
$$;

create function public.zeladoria_mutirao_inscrever(op uuid, alvo uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare eu uuid := genesis_private.curso_pessoa(); a genesis_private.agenda_atividades%rowtype;
  cmd jsonb := jsonb_build_array(alvo); anterior uuid;
begin
  if eu is null or not genesis_private.modo_genesiano_ativo() then
    raise exception 'Entre no Modo Genesiano para se inscrever.' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('zeladoria-mutiroes', 0));
  select x.* into a from genesis_private.agenda_atividades x join genesis_private.zeladoria_mutiroes m using (atividade_id)
    where x.atividade_id = alvo;
  if not found or not genesis_private.gc_genesiano(eu,a.campus_id) then
    raise exception 'Mutirão indisponível para seu vínculo.' using errcode = '42501';
  end if;
  anterior := genesis_private.iniciar('zeladoria_mutirao_inscrever',op,cmd);
  if anterior is not null then return anterior; end if;
  if exists(select 1 from genesis_private.zeladoria_mutirao_inscricoes i where i.atividade_id = alvo and i.pessoa_id = eu) then return alvo; end if;
  if a.estado <> 'confirmada' or (a.inicio_local at time zone a.fuso) <= clock_timestamp() then
    raise exception 'Inscrições encerradas.' using errcode = '22023';
  end if;
  if not exists(select 1 from genesis_private.cadastro_pessoal d where d.pessoa_id = eu
      and d.nascimento <= current_date - interval '18 years') then
    raise exception 'A inscrição requer maioridade confirmada. Procure a Secretaria para verificar seu cadastro.' using errcode = '22023';
  end if;
  if genesis_private.zeladoria_mutirao_conflito(alvo,eu,tstzrange(a.inicio_local at time zone a.fuso,a.fim_local at time zone a.fuso,'[)')) then
    raise exception 'Você já tem um compromisso no horário deste mutirão.' using errcode = '22023';
  end if;
  insert into genesis_private.zeladoria_mutirao_inscricoes(atividade_id,pessoa_id) values(alvo,eu);
  perform genesis_private.auditar('zeladoria_mutirao_inscrever',op,cmd,'zeladoria_mutirao',alvo,a.campus_id,null);
  return alvo;
end
$$;

create function public.zeladoria_mutirao_presenca(op uuid, campus uuid, alvo uuid, pessoa uuid, presente boolean) returns uuid
language plpgsql security definer set search_path = '' as $$
declare cmd jsonb := jsonb_build_array(campus,alvo,pessoa,presente); anterior uuid;
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  anterior := genesis_private.iniciar('zeladoria_mutirao_presenca',op,cmd);
  if anterior is not null then return anterior; end if;
  perform pg_advisory_xact_lock(hashtextextended('zeladoria-mutiroes', 0));
  if presente is null or not exists (
    select 1 from genesis_private.agenda_atividades a where a.atividade_id = alvo and a.campus_id = campus
      and a.estado <> 'cancelada' and (a.inicio_local at time zone a.fuso) <= clock_timestamp()
  ) then raise exception 'A presença fica disponível a partir do início do mutirão.' using errcode = '22023'; end if;
  update genesis_private.zeladoria_mutirao_inscricoes i
    set presente_em = case when presente then coalesce(i.presente_em,clock_timestamp()) end,
      presente_por = case when presente then coalesce(i.presente_por,genesis_private.ator()) end
    where i.atividade_id = alvo and i.pessoa_id = pessoa;
  if not found then raise exception 'Inscrição não encontrada.' using errcode = '22023'; end if;
  perform genesis_private.auditar('zeladoria_mutirao_presenca',op,cmd,'zeladoria_mutirao',alvo,campus,null);
  return alvo;
end
$$;

create function public.zeladoria_mutirao_gestao(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  return jsonb_build_object(
    'espacos',coalesce((select jsonb_agg(jsonb_build_object('id',e.espaco_id,'nome',e.nome) order by e.nome)
      from genesis_private.igrejas_espacos e where e.campus_id = campus and e.ativo),'[]'),
    'mutiroes',coalesce((select jsonb_agg(genesis_private.zeladoria_mutirao_item(a.atividade_id) ||
        jsonb_build_object('inscritos',coalesce((select jsonb_agg(jsonb_build_object(
          'id',p.pessoa_id,'nome',p.nome,'presente',i.presente_em is not null) order by p.nome)
        from genesis_private.zeladoria_mutirao_inscricoes i join public.pessoas p using (pessoa_id)
        where i.atividade_id = a.atividade_id),'[]')) order by a.inicio_local desc)
      from genesis_private.agenda_atividades a join genesis_private.zeladoria_mutiroes m using (atividade_id)
      where a.campus_id = campus),'[]'));
end
$$;

revoke all on function genesis_private.zeladoria_mutirao_item(uuid),genesis_private.zeladoria_mutirao_conflito(uuid,uuid,tstzrange),
  genesis_private.zeladoria_mutirao_proteger_revisao() from public, anon, authenticated;
revoke all on function public.zeladoria_mutirao_gestao(uuid),public.zeladoria_mutirao_pessoal(uuid),
  public.zeladoria_mutirao_salvar(uuid,uuid,uuid,text,timestamp,timestamp,uuid[],boolean),
  public.zeladoria_mutirao_inscrever(uuid,uuid),public.zeladoria_mutirao_presenca(uuid,uuid,uuid,uuid,boolean) from public, anon;
grant execute on function public.zeladoria_mutirao_gestao(uuid),public.zeladoria_mutirao_pessoal(uuid),
  public.zeladoria_mutirao_salvar(uuid,uuid,uuid,text,timestamp,timestamp,uuid[],boolean),
  public.zeladoria_mutirao_inscrever(uuid,uuid),public.zeladoria_mutirao_presenca(uuid,uuid,uuid,uuid,boolean) to authenticated;
