-- DIAG-COMUNICACAO-MASTER-20261206 / DIR-CODEX-COMUNICACAO-RC7-20261206.
-- Descompasso: comunicacao_contexto lista o campus para a gestão (permite('gestao')) sem exigir pessoa vinculada,
-- mas comunicacao_painel e comunicacao_necessidades_agenda recusavam (42501) antes de avaliar a gestão quando o
-- usuário interno não tem pessoa vinculada. Correção: retirar somente a exigência de pessoa da primeira barreira.
-- Preservados: sessão válida (comunicacao_pessoa/permite), Modo Genesiano, campus ativo, mapa consultável e a
-- autorização (líder, gestão ou eixo). Sem pessoa, não há papel de líder nem eixo (as auxiliares comparam por
-- igualdade) e não há "minhas demandas" (r.solicitante=pessoa é falso). Abrir demanda continua exigindo pessoa.
-- Reversão: reaplicar as definições anteriores (mesmo texto com "pessoa is null or" na primeira barreira).

create or replace function public.comunicacao_painel(campus uuid, antes timestamp with time zone default null::timestamp with time zone, anterior_id uuid default null::uuid)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare pessoa uuid:=genesis_private.comunicacao_pessoa(); lider boolean; gestao boolean; eixos jsonb;
begin
  if campus is null or not exists(select 1 from public.campus c where c.ativo and c.campus_id=campus)
    or genesis_private.modo_genesiano_ativo() then
    raise exception 'Painel indisponível' using errcode='42501';
  end if;
  lider:=coalesce(genesis_private.comunicacao_papel(campus,pessoa)='lider',false);
  gestao:=coalesce(genesis_private.permite('gestao',campus),false);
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
$function$;

create or replace function public.comunicacao_necessidades_agenda(campus uuid)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare pessoa uuid:=genesis_private.comunicacao_pessoa();
begin
  if genesis_private.modo_genesiano_ativo()
    or not coalesce(genesis_private.pode_consultar_mapa(campus),false)
    or not (coalesce(genesis_private.comunicacao_papel(campus,pessoa)='lider',false)
      or coalesce(genesis_private.permite('gestao',campus),false)) then
    raise exception 'Necessidades da Comunicação indisponíveis' using errcode='42501';
  end if;
  return coalesce((
    select jsonb_object_agg(d.ocorrencia_id,d.funcoes) from (
      select n.ocorrencia_id,jsonb_agg(jsonb_build_object('funcao',f.nome,'vagas',n.vagas) order by f.nome) funcoes
      from (
        select distinct on (s.ocorrencia_id,s.funcao_id) s.ocorrencia_id,s.funcao_id,s.vagas
        from genesis_private.escala_necessidades s
        join genesis_private.funcoes_ministeriais f1 using(funcao_id)
        join public.componentes_institucionais m using(componente_id)
        where s.campus_id=campus and m.codigo in ('midia','comunicacao')
        order by s.ocorrencia_id,s.funcao_id,s.versao desc
      ) n join genesis_private.funcoes_ministeriais f using(funcao_id)
      where n.vagas>0 group by n.ocorrencia_id
    ) d
  ),'{}'::jsonb);
end;
$function$;
