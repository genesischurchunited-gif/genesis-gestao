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
