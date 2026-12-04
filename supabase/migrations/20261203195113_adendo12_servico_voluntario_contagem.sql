set local lock_timeout='3s';
create table genesis_private.voluntario_servicos (
  ocorrencia uuid primary key,
  campus_id uuid not null references public.campus(campus_id),
  dia date not null,
  iniciado_em timestamptz not null,
  titulo text not null,
  versao integer not null check (versao>0),
  publicado boolean not null default false
);
create index voluntario_servicos_campus_dia on genesis_private.voluntario_servicos(campus_id,dia);

create table genesis_private.voluntario_designacoes (
  ocorrencia uuid not null references genesis_private.voluntario_servicos(ocorrencia),
  pessoa uuid not null references public.pessoas(pessoa_id),
  funcoes text[] not null check (cardinality(funcoes)>0),
  primary key(ocorrencia,pessoa)
);
create index voluntario_designacoes_pessoa on genesis_private.voluntario_designacoes(pessoa,ocorrencia);

create table genesis_private.voluntario_designacoes_historico (
  ocorrencia uuid not null references genesis_private.voluntario_servicos(ocorrencia),
  versao integer not null,
  pessoa uuid not null references public.pessoas(pessoa_id),
  funcoes text[] not null,
  publicado boolean not null,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  registrada_em timestamptz not null default statement_timestamp(),
  primary key(ocorrencia,versao)
);

create table genesis_private.voluntario_contagens (
  ocorrencia uuid not null references genesis_private.voluntario_servicos(ocorrencia),
  versao integer not null check(versao>0),
  templo integer not null check(templo>=0),
  visitantes integer not null check(visitantes between 0 and templo),
  seeds integer not null check(seeds>=0),
  rise integer not null check(rise>=0),
  legacy integer not null check(legacy>=0),
  justificativa text,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  registrada_em timestamptz not null default statement_timestamp(),
  primary key(ocorrencia,versao),
  check(versao=1 or (justificativa is not null and char_length(btrim(justificativa)) between 1 and 1000))
);
alter table genesis_private.voluntario_servicos enable row level security;
alter table genesis_private.voluntario_designacoes enable row level security;
alter table genesis_private.voluntario_designacoes_historico enable row level security;
alter table genesis_private.voluntario_contagens enable row level security;
revoke all on genesis_private.voluntario_servicos,genesis_private.voluntario_designacoes,
  genesis_private.voluntario_designacoes_historico,genesis_private.voluntario_contagens from public,anon,authenticated,service_role;

create function genesis_private.voluntario_elegivel(pessoa_alvo uuid,campus_alvo uuid,data_servico date) returns boolean
language sql stable security definer set search_path='' as $$
  select exists (
    select 1 from genesis_private.cadastro_pessoal d
    where d.pessoa_id=pessoa_alvo and d.nascimento is not null
      and d.nascimento<=least(current_date,data_servico)-interval '18 years'
  ) and genesis_private.gc_genesiano(pessoa_alvo,campus_alvo)
    and coalesce((select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h
      where h.pessoa_id=pessoa_alvo order by h.sequencia desc limit 1),'')='genesiano_membro'
$$;

create function genesis_private.voluntario_ocorrencia(campus uuid,ocorrencia uuid,dia date) returns jsonb
language sql stable security definer set search_path='' as $$
  select x from (select genesis_private.agenda_resolver(campus,ocorrencia,dia) x) o
  where x->>'fonte' in ('agenda','igrejas')
    and x->>'estado' in ('planejada','confirmada','realizada')
    and x->>'visibilidade'='campus' and x->>'modalidade' in ('presencial','hibrida')
$$;

create function public.voluntario_escalar(op uuid,campus uuid,ocorrencia uuid,dia date,
  pessoa uuid,funcoes text[],versao_esperada integer,publicar boolean)
returns uuid language plpgsql security definer set search_path='' as $$
declare evento jsonb; item genesis_private.voluntario_servicos; resultado uuid; tarefas text[];
  cmd jsonb;
begin
  if campus is null or not genesis_private.permite('gestao',campus) then
    raise exception 'Escala indisponível para esta sessão' using errcode='42501';
  end if;
  select coalesce(array_agg(distinct tarefa order by tarefa),'{}') into tarefas from unnest(funcoes) tarefa;
  cmd:=jsonb_build_array(campus,ocorrencia,dia,pessoa,tarefas,versao_esperada,publicar);
  resultado:=genesis_private.iniciar('voluntario_escalar',op,cmd);
  if resultado is not null then return resultado; end if;
  if ocorrencia is null or dia is null or pessoa is null or publicar is null then
    raise exception 'Confira a ocorrência e o voluntário' using errcode='22023';
  end if;
  perform 1 from public.campus c where c.campus_id=campus and c.ativo for update;
  evento:=genesis_private.voluntario_ocorrencia(campus,ocorrencia,dia);
  if evento is null then raise exception 'Ocorrência indisponível na Agenda' using errcode='22023'; end if;
  select s.* into item from genesis_private.voluntario_servicos s where s.ocorrencia=voluntario_escalar.ocorrencia for update;
  if item.ocorrencia is not null and item.campus_id<>campus then
    raise exception 'Ocorrência indisponível' using errcode='42501';
  end if;
  if item.versao is distinct from versao_esperada then
    raise exception 'A escala mudou. Reabra antes de salvar.' using errcode='40001';
  end if;
  if cardinality(tarefas)>0 and (
    array_position(tarefas,null) is not null or not (tarefas <@ array[
      'Recepção','Porta principal/entrada','Estacionamento','Porta interna do templo','Altar','Galeria','Escada','Recepção Kids'
    ]) or not genesis_private.voluntario_elegivel(pessoa,campus,dia)
  ) then raise exception 'Confira a elegibilidade e as funções do integrante' using errcode='22023'; end if;
  if cardinality(tarefas)=0 and not exists (
    select 1 from genesis_private.voluntario_designacoes a
    where a.ocorrencia=voluntario_escalar.ocorrencia and a.pessoa=voluntario_escalar.pessoa
  ) then raise exception 'Informe alguma função para uma designação nova' using errcode='22023'; end if;

  insert into genesis_private.voluntario_servicos as s(ocorrencia,campus_id,dia,iniciado_em,titulo,versao,publicado)
  values(ocorrencia,campus,dia,(evento->>'inicio_utc')::timestamptz,evento->>'titulo',1,publicar)
  on conflict on constraint voluntario_servicos_pkey do update
    set versao=s.versao+1,publicado=s.publicado or excluded.publicado,
        dia=excluded.dia,iniciado_em=excluded.iniciado_em,titulo=excluded.titulo;
  if cardinality(tarefas)=0 then
    delete from genesis_private.voluntario_designacoes a
    where a.ocorrencia=voluntario_escalar.ocorrencia and a.pessoa=voluntario_escalar.pessoa;
  else
    insert into genesis_private.voluntario_designacoes(ocorrencia,pessoa,funcoes) values(ocorrencia,pessoa,tarefas)
    on conflict on constraint voluntario_designacoes_pkey do update set funcoes=excluded.funcoes;
  end if;
  insert into genesis_private.voluntario_designacoes_historico(ocorrencia,versao,pessoa,funcoes,publicado,autor)
  values(ocorrencia,coalesce(item.versao,0)+1,pessoa,tarefas,coalesce(item.publicado,false) or publicar,genesis_private.ator());
  perform genesis_private.auditar('voluntario_escalar',op,cmd,'voluntario_servico',ocorrencia,campus,null);
  return ocorrencia;
end;
$$;

create function public.voluntario_contar(op uuid,campus uuid,ocorrencia uuid,versao_esperada integer,
  templo integer,visitantes integer,seeds integer,rise integer,legacy integer,justificativa text)
returns uuid language plpgsql security definer set search_path='' as $$
declare servico genesis_private.voluntario_servicos;
  pessoa_atual uuid:=genesis_private.comunicacao_pessoa();
  anterior integer;
  evento jsonb;
  retorno uuid;
  motivo text:=nullif(btrim(justificativa),'');
  cmd jsonb:=jsonb_build_array(campus,ocorrencia,versao_esperada,templo,visitantes,seeds,rise,legacy,motivo);
begin
  select s.* into servico from genesis_private.voluntario_servicos s
  where s.ocorrencia=voluntario_contar.ocorrencia and s.campus_id=campus and s.publicado for update;
  if servico.ocorrencia is null or pessoa_atual is null or genesis_private.modo_genesiano_ativo()
    or not genesis_private.voluntario_elegivel(pessoa_atual,campus,servico.dia)
    or not exists(select 1 from genesis_private.voluntario_designacoes a
      where a.ocorrencia=servico.ocorrencia and a.pessoa=pessoa_atual)
  then raise exception 'Contagem disponível somente aos voluntários escalados neste culto' using errcode='42501'; end if;
  retorno:=genesis_private.iniciar('voluntario_contar',op,cmd);
  if retorno is not null then return retorno; end if;
  evento:=genesis_private.voluntario_ocorrencia(campus,ocorrencia,servico.dia);
  if evento is null or (evento->>'inicio_utc')::timestamptz>statement_timestamp() then
    raise exception 'Confira se o culto já começou e está disponível na Agenda' using errcode='22023';
  end if;
  select max(c.versao) into anterior from genesis_private.voluntario_contagens c where c.ocorrencia=voluntario_contar.ocorrencia;
  if anterior is distinct from versao_esperada then
    raise exception 'A contagem mudou. Reabra antes de salvar.' using errcode='40001';
  end if;
  if templo is null or visitantes is null or seeds is null or rise is null or legacy is null
    or least(templo,visitantes,seeds,rise,legacy)<0 or visitantes>templo
    or (anterior is not null and motivo is null) or char_length(motivo)>1000 then
    raise exception 'Confira os valores e informe o motivo ao corrigir' using errcode='22023';
  end if;
  insert into genesis_private.voluntario_contagens(ocorrencia,versao,templo,visitantes,seeds,rise,legacy,justificativa,autor)
  values(ocorrencia,coalesce(anterior,0)+1,templo,visitantes,seeds,rise,legacy,motivo,genesis_private.ator());
  perform genesis_private.auditar('voluntario_contar',op,cmd,'voluntario_contagem',ocorrencia,campus,null);
  return ocorrencia;
end;
$$;

create function public.voluntario_painel(campus uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare pessoa_atual uuid:=genesis_private.comunicacao_pessoa(); gerir boolean:=genesis_private.permite('gestao',campus);
begin
  if campus is null or pessoa_atual is null or genesis_private.modo_genesiano_ativo() or not (
    gerir or (genesis_private.gc_genesiano(pessoa_atual,campus) and exists (
      select 1 from genesis_private.voluntario_designacoes a join genesis_private.voluntario_servicos s using(ocorrencia)
      where a.pessoa=pessoa_atual and s.campus_id=campus and s.publicado))
  ) then raise exception 'Painel indisponível neste campus' using errcode='42501'; end if;
  if de is null or ate is null or ate<de or ate-de>62 then
    raise exception 'Selecione um período de até 63 dias' using errcode='22023'; end if;
  return jsonb_build_object('gerir',gerir,'servicos',(
    select coalesce(jsonb_agg(to_jsonb(s)||jsonb_build_object(
      'escalado',exists(select 1 from genesis_private.voluntario_designacoes a where a.ocorrencia=s.ocorrencia and a.pessoa=pessoa_atual),
      'equipe',(select coalesce(jsonb_agg(jsonb_build_object('pessoa',p.pessoa_id,'nome',p.nome,'funcoes',a.funcoes) order by p.nome),'[]')
        from genesis_private.voluntario_designacoes a join public.pessoas p on p.pessoa_id=a.pessoa where a.ocorrencia=s.ocorrencia),
      'contagem',(select to_jsonb(c)-'autor'-'ocorrencia'-'justificativa'||jsonb_build_object(
        'total_kids',c.seeds::bigint+c.rise+c.legacy,'total',c.templo::bigint+c.seeds+c.rise+c.legacy)
        from genesis_private.voluntario_contagens c where c.ocorrencia=s.ocorrencia order by c.versao desc limit 1),
      'historico',case when gerir then (select coalesce(jsonb_agg((to_jsonb(c)-'autor'-'ocorrencia')||
        jsonb_build_object('autor_nome',p.nome) order by c.versao desc),'[]')
        from genesis_private.voluntario_contagens c join genesis_private.usuarios u on u.usuario_id=c.autor
        left join public.pessoas p on p.pessoa_id=u.pessoa_id where c.ocorrencia=s.ocorrencia) else '[]' end
    ) order by s.iniciado_em),'[]')
    from genesis_private.voluntario_servicos s where s.campus_id=campus and s.dia between de and ate
      and (gerir or s.publicado)
  ));
end;
$$;

create function public.voluntario_campus() returns jsonb
language sql stable security definer set search_path='' as $$
  select coalesce(jsonb_agg(c.campus_id order by c.nome),'[]')
  from public.campus c where c.ativo and not genesis_private.modo_genesiano_ativo()
   and (genesis_private.permite('gestao',c.campus_id) or (
     genesis_private.gc_genesiano(genesis_private.comunicacao_pessoa(),c.campus_id)
     and exists(select 1 from genesis_private.voluntario_designacoes a join genesis_private.voluntario_servicos s using(ocorrencia)
       where s.campus_id=c.campus_id and s.publicado and a.pessoa=genesis_private.comunicacao_pessoa())
   ))
$$;

revoke all on function genesis_private.voluntario_elegivel(uuid,uuid,date),genesis_private.voluntario_ocorrencia(uuid,uuid,date)
  from public,anon,authenticated,service_role;
revoke all on function public.voluntario_campus(),public.voluntario_painel(uuid,date,date),
  public.voluntario_escalar(uuid,uuid,uuid,date,uuid,text[],integer,boolean),
  public.voluntario_contar(uuid,uuid,uuid,integer,integer,integer,integer,integer,integer,text)
  from public,anon,authenticated,service_role;
grant execute on function public.voluntario_campus(),public.voluntario_painel(uuid,date,date),
  public.voluntario_escalar(uuid,uuid,uuid,date,uuid,text[],integer,boolean),
  public.voluntario_contar(uuid,uuid,uuid,integer,integer,integer,integer,integer,integer,text) to authenticated;

-- A contagem anterior permanece disponível para consulta do histórico.
revoke execute on function public.registrar_culto(uuid,uuid,uuid,integer,uuid,date,time,integer,integer,jsonb)
  from public,anon,authenticated,service_role;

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
     or exists(select 1 from genesis_private.voluntario_designacoes a
       join genesis_private.voluntario_servicos v using(ocorrencia)
       where v.publicado and a.pessoa=u.pessoa_id
         and genesis_private.voluntario_elegivel(u.pessoa_id,v.campus_id,v.dia))
   )
$$;


insert into genesis_private.impactos_processos
 (regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values ('servico-voluntario-contagem','Serviço Voluntário','Contagem oficial por culto da Agenda, operação por pessoa escalada e revisão auditada.',
 'Adendo 12 — Contagem oficial','0.5.0','0.5.1','A designar',date '2026-12-03');

notify pgrst, 'reload schema';