create table genesis_private.connect_encaminhamentos_gc (
  encaminhamento_id uuid primary key default gen_random_uuid(),
  contato_id uuid not null references genesis_private.connect_contatos,
  gc_id uuid not null references genesis_private.gcs,
  criado_em timestamptz not null default statement_timestamp(),
  criado_por uuid not null references genesis_private.usuarios,
  recebido_em timestamptz,
  recebido_por uuid references genesis_private.usuarios,
  resultado text check (resultado in ('conectado','nao_conectado')),
  concluido_em timestamptz,
  concluido_por uuid references genesis_private.usuarios
);
create unique index connect_encaminhamentos_gc_abertos on genesis_private.connect_encaminhamentos_gc(contato_id,gc_id) where concluido_em is null;
create index connect_encaminhamentos_gc_destino on genesis_private.connect_encaminhamentos_gc(gc_id,criado_em);
alter table genesis_private.connect_encaminhamentos_gc enable row level security;
revoke all on genesis_private.connect_encaminhamentos_gc from public,anon,authenticated,service_role;

create function genesis_private.connect_pode_encaminhar(campus uuid, alvo uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select exists (
    select 1 from genesis_private.connect_contatos c
    cross join lateral (select genesis_private.connect_pessoa() pessoa) a
    cross join lateral (select genesis_private.connect_papel(campus,a.pessoa) papel) b
    where c.contato_id=alvo and c.campus_id=campus and a.pessoa is not null
      and (b.papel in ('lider','auxiliar') or (b.papel='integrante' and c.responsavel=a.pessoa))
  )
$$;

create function public.connect_gc_opcoes(campus uuid, alvo uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
  if not genesis_private.connect_pode_encaminhar(campus,alvo) then
    raise exception 'Acompanhamento indisponível' using errcode='42501';
  end if;
  return jsonb_build_object('grupos',(
    select coalesce(jsonb_agg(jsonb_build_object('id',g.gc_id,'nome',g.nome,'bairro',g.bairro,'dia_semana',g.dia_semana,'horario',g.horario,'perfil',g.perfil) order by g.nome),'[]')
    from genesis_private.gcs g
    where g.campus_id=campus and g.ativo and exists (
      select 1 from genesis_private.gc_liderancas l where l.gc_id=g.gc_id and l.fim is null
      and l.inicio<=statement_timestamp() and genesis_private.gc_genesiano(l.pessoa_id,campus)
    )
  ),'historico',(
    select coalesce(jsonb_agg(jsonb_build_object('gc',g.nome,'data',e.criado_em,'recebido_em',e.recebido_em,'resultado',e.resultado) order by e.criado_em desc),'[]')
    from genesis_private.connect_encaminhamentos_gc e join genesis_private.gcs g using(gc_id)
    where e.contato_id=alvo and g.campus_id=campus
  ));
end $$;

create function public.connect_gc_enviar(op uuid, campus uuid, alvo uuid, grupo uuid) returns uuid
language plpgsql security definer set search_path='' as $$
declare id uuid; cmd jsonb:=jsonb_build_array(campus,alvo,grupo);
begin
  if not genesis_private.connect_pode_encaminhar(campus,alvo) then
    raise exception 'Acompanhamento indisponível' using errcode='42501';
  end if;
  id:=genesis_private.iniciar('connect_gc_enviar',op,cmd);
  if id is not null then return id; end if;
  perform 1 from genesis_private.connect_contatos c where c.contato_id=alvo and c.campus_id=campus and c.encerrado_em is null for update;
  if not found or not genesis_private.connect_pode_encaminhar(campus,alvo) or not exists (
    select 1 from genesis_private.gcs g join genesis_private.gc_liderancas l using(gc_id)
    where g.gc_id=grupo and g.campus_id=campus and g.ativo and l.fim is null
      and l.inicio<=statement_timestamp() and genesis_private.gc_genesiano(l.pessoa_id,campus)
  ) then raise exception 'Contato ou grupo indisponível para encaminhamento' using errcode='42501'; end if;
  insert into genesis_private.connect_encaminhamentos_gc(contato_id,gc_id,criado_por)
  values(alvo,grupo,genesis_private.ator())
  on conflict(contato_id,gc_id) where concluido_em is null do nothing returning encaminhamento_id into id;
  if id is null then
    select e.encaminhamento_id into strict id from genesis_private.connect_encaminhamentos_gc e
    where e.contato_id=alvo and e.gc_id=grupo and e.concluido_em is null;
  end if;
  perform genesis_private.auditar('connect_gc_enviar',op,cmd,'connect_encaminhamento_gc',id,campus,null);
  return id;
end $$;

create function genesis_private.connect_gc_destinatario(grupo uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select exists (
    select 1 from genesis_private.gc_liderancas l join genesis_private.gcs g using(gc_id)
    where l.gc_id=grupo and l.pessoa_id=genesis_private.connect_pessoa() and g.ativo
      and l.fim is null and l.inicio<=statement_timestamp() and genesis_private.gc_genesiano(l.pessoa_id,g.campus_id)
  )
$$;

create function public.connect_gc_recebidos(campus uuid) returns jsonb
language sql stable security definer set search_path='' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id',e.encaminhamento_id,'nome',c.nome,'gc',g.nome,'data',e.criado_em,
    'recebido_em',e.recebido_em,'resultado',e.resultado) order by e.criado_em desc),'[]')
  from genesis_private.connect_encaminhamentos_gc e join genesis_private.gcs g using(gc_id)
  join genesis_private.connect_contatos c using(contato_id)
  where g.campus_id=campus and c.campus_id=campus and genesis_private.connect_gc_destinatario(g.gc_id)
$$;

create function public.connect_gc_responder(op uuid, campus uuid, alvo uuid, resposta text) returns uuid
language plpgsql security definer set search_path='' as $$
declare e genesis_private.connect_encaminhamentos_gc%rowtype; cmd jsonb:=jsonb_build_array(campus,alvo,resposta); id uuid;
begin
  select x.* into e from genesis_private.connect_encaminhamentos_gc x join genesis_private.gcs g using(gc_id)
  where x.encaminhamento_id=alvo and g.campus_id=campus and genesis_private.connect_gc_destinatario(g.gc_id);
  if not found then raise exception 'Encaminhamento indisponível' using errcode='42501'; end if;
  id:=genesis_private.iniciar('connect_gc_responder',op,cmd);
  if id is not null then return id; end if;
  select * into e from genesis_private.connect_encaminhamentos_gc x where x.encaminhamento_id=alvo for update;
  if not found or not genesis_private.connect_gc_destinatario(e.gc_id) then
    raise exception 'Encaminhamento indisponível' using errcode='42501';
  end if;
  if resposta is null or resposta not in ('recebido','conectado','nao_conectado') or e.concluido_em is not null then
    raise exception 'Resposta incompatível com o encaminhamento' using errcode='22023';
  end if;
  if resposta='recebido' then
    update genesis_private.connect_encaminhamentos_gc set recebido_em=coalesce(recebido_em,statement_timestamp()),
      recebido_por=coalesce(recebido_por,genesis_private.ator()) where encaminhamento_id=alvo;
  else
    if e.recebido_em is null then raise exception 'Confirme o recebimento primeiro' using errcode='22023'; end if;
    update genesis_private.connect_encaminhamentos_gc set resultado=resposta,concluido_em=statement_timestamp(),
      concluido_por=genesis_private.ator() where encaminhamento_id=alvo;
  end if;
  perform genesis_private.auditar('connect_gc_responder',op,cmd,'connect_encaminhamento_gc',alvo,campus,null);
  return alvo;
end $$;

revoke all on function genesis_private.connect_pode_encaminhar(uuid,uuid),genesis_private.connect_gc_destinatario(uuid),
 public.connect_gc_opcoes(uuid,uuid),public.connect_gc_enviar(uuid,uuid,uuid,uuid),
 public.connect_gc_recebidos(uuid),public.connect_gc_responder(uuid,uuid,uuid,text) from public,anon,authenticated,service_role;
grant execute on function public.connect_gc_opcoes(uuid,uuid),public.connect_gc_enviar(uuid,uuid,uuid,uuid),
 public.connect_gc_recebidos(uuid),public.connect_gc_responder(uuid,uuid,uuid,text) to authenticated;
