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
