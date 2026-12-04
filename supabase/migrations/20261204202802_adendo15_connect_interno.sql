create table genesis_private.connect_equipe (
  designacao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus,
  pessoa_id uuid not null references public.pessoas,
  papel text not null check (papel in ('lider','auxiliar','integrante')),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz,
  autor uuid not null references genesis_private.usuarios
);
create unique index connect_equipe_ativa on genesis_private.connect_equipe(campus_id,pessoa_id) where fim_em is null;

create table genesis_private.connect_contatos (
  contato_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus,
  pessoa_id uuid references public.pessoas,
  nome text not null check (char_length(nome) between 3 and 160),
  sexo text not null check (sexo in ('masculino','feminino')),
  nascimento date not null,
  telefone text not null check (telefone ~ '^[0-9]{8,15}$'),
  cidade text not null check (char_length(cidade) between 1 and 100),
  bairro text not null check (char_length(bairro) between 1 and 100),
  classificacao text not null check (classificacao in ('novo_convertido','filho_prodigo','visitante','nao_enturmado')),
  intencao text not null check (intencao in ('integrar','visitando','indeciso')),
  responsavel uuid references public.pessoas,
  recebido_em timestamptz not null default statement_timestamp(),
  iniciado_em timestamptz not null default statement_timestamp(),
  prazo_em timestamptz not null default (statement_timestamp()+interval '21 days'),
  encerrado_em timestamptz,
  motivo text check (motivo in ('integrado','sem_integracao','sem_retorno','nao_deseja','outro')),
  versao integer not null default 1,
  check ((encerrado_em is null)=(motivo is null))
);
create unique index connect_identidade_local on genesis_private.connect_contatos(campus_id,lower(nome),nascimento,telefone);
create unique index connect_pessoa_local on genesis_private.connect_contatos(campus_id,pessoa_id) where pessoa_id is not null;
create index connect_contatos_responsavel on genesis_private.connect_contatos(campus_id,responsavel,recebido_em desc);

create table genesis_private.connect_historico (
  evento_id uuid primary key default gen_random_uuid(),
  contato_id uuid not null references genesis_private.connect_contatos,
  tipo text not null check (tipo in ('acolhimento','atribuicao','contato','revisao','encerramento','reabertura','prorrogacao','vinculacao')),
  autor uuid references genesis_private.usuarios,
  registrado_em timestamptz not null default statement_timestamp(),
  dados jsonb not null check (jsonb_typeof(dados)='object')
);
create index connect_historico_contato on genesis_private.connect_historico(contato_id,registrado_em desc);
alter table genesis_private.connect_equipe enable row level security;
alter table genesis_private.connect_contatos enable row level security;
alter table genesis_private.connect_historico enable row level security;
revoke all on genesis_private.connect_equipe,genesis_private.connect_contatos,genesis_private.connect_historico from public,anon,authenticated,service_role;

create function genesis_private.connect_pessoa() returns uuid
language sql stable security definer set search_path='' as $$
  select u.pessoa_id from genesis_private.usuarios u
  join auth.sessions s on s.user_id=auth.uid() and s.id::text=auth.jwt()->>'session_id'
  where u.usuario_id=genesis_private.ator()
    and (s.not_after is null or s.not_after>statement_timestamp())
    and not genesis_private.modo_genesiano_ativo()
$$;

create function genesis_private.connect_papel(campus uuid, pessoa uuid) returns text
language sql stable security definer set search_path='' as $$
  select e.papel from genesis_private.connect_equipe e
  where e.campus_id=campus and e.pessoa_id=pessoa and e.fim_em is null
    and e.inicio_em<=statement_timestamp() and genesis_private.gc_genesiano(pessoa,campus)
$$;

create function public.connect_contexto() returns jsonb
language sql stable security definer set search_path='' as $$
  select coalesce(jsonb_agg(c.campus_id order by c.nome),'[]'::jsonb)
  from public.campus c
  where c.ativo and genesis_private.connect_pessoa() is not null
    and (genesis_private.connect_papel(c.campus_id,genesis_private.connect_pessoa()) is not null
      or genesis_private.pessoas_admin(c.campus_id))
$$;

create function public.connect_equipe_definir(op uuid, campus uuid, pessoa uuid, papel text) returns uuid
language plpgsql security definer set search_path='' as $$
declare ator uuid:=genesis_private.connect_pessoa(); id uuid; cmd jsonb:=jsonb_build_array(campus,pessoa,papel);
begin
  if ator is null or ator=pessoa or not genesis_private.pessoas_admin(campus)
    or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Designação indisponível' using errcode='42501';
  end if;
  if papel is null or papel not in ('lider','auxiliar','integrante','retirar') or pessoa is null then
    raise exception 'Escolha uma designação válida' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('connect_equipe_definir',op,cmd);
  if id is not null then return id; end if;
  if papel<>'retirar' and not genesis_private.gc_genesiano(pessoa,campus) then
    raise exception 'A pessoa precisa possuir vínculo ativo neste campus' using errcode='42501';
  end if;
  update genesis_private.connect_equipe e set fim_em=statement_timestamp()
    where e.campus_id=campus and e.pessoa_id=pessoa and e.fim_em is null returning designacao_id into id;
  if papel<>'retirar' then
    insert into genesis_private.connect_equipe(campus_id,pessoa_id,papel,autor)
      values(campus,pessoa,papel,genesis_private.ator()) returning designacao_id into id;
  elsif id is null then
    raise exception 'Designação ativa não encontrada' using errcode='22023';
  end if;
  perform genesis_private.auditar('connect_equipe_definir',op,cmd,'connect_equipe',id,campus,null);
  return id;
end $$;

create function public.connect_painel(campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p); admin boolean;
begin
  admin:=genesis_private.pessoas_admin(campus);
  if p is null or (papel is null and not admin) or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Connect indisponível para este campus' using errcode='42501';
  end if;
  return jsonb_build_object('papel',papel,'admin',admin,'agora',statement_timestamp(),
    'fuso',(select c.fuso_iana from public.campus c where c.campus_id=campus),
    'equipe',case when admin or papel in ('lider','auxiliar') then (
      select coalesce(jsonb_agg(jsonb_build_object('pessoa',x.pessoa_id,'nome',x.nome,'papel',e.papel) order by x.nome),'[]'::jsonb)
      from genesis_private.connect_equipe e join public.pessoas x using(pessoa_id)
      where e.campus_id=campus and e.fim_em is null and genesis_private.gc_genesiano(x.pessoa_id,campus)
    ) else '[]'::jsonb end,
    'contatos',coalesce((
      select jsonb_agg(to_jsonb(q) order by q.recebido_em desc)
      from (
        select c.contato_id,c.nome,c.telefone,c.cidade,c.bairro,c.classificacao,c.intencao,c.responsavel,c.versao,
          c.recebido_em,c.iniciado_em,c.prazo_em,c.encerrado_em,c.motivo,
          exists(select 1 from genesis_private.connect_historico h where h.contato_id=c.contato_id
            and h.tipo='contato' and h.registrado_em>=c.iniciado_em) as tentativa,
          (select max(h.registrado_em) from genesis_private.connect_historico h
            where h.contato_id=c.contato_id and h.tipo='contato' and h.registrado_em>=c.iniciado_em) as ultimo_contato
        from genesis_private.connect_contatos c
        where c.campus_id=campus and (papel in ('lider','auxiliar') or (papel='integrante' and c.responsavel=p))
      ) q
    ),'[]'::jsonb));
end $$;

create function public.connect_acolher(op uuid, campus uuid, ficha jsonb) returns uuid
language plpgsql security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p); id uuid;
  nome_normal text:=regexp_replace(btrim(ficha->>'nome'),'[[:space:]]+',' ','g');
  cel text:=regexp_replace(ficha->>'telefone','[^0-9]','','g');
  nascimento_local date:=(ficha->>'nascimento')::date;
  canal text:=ficha->>'canal';
  cmd jsonb:=jsonb_build_array(campus,ficha);
begin
  if p is null or papel is null then raise exception 'Acolhimento indisponível' using errcode='42501'; end if;
  if canal is null or canal not in ('recepcao','sala_pastoral','connect','outro')
    or jsonb_typeof(ficha->'primeira_visita') is distinct from 'boolean'
    or nascimento_local is null or nascimento_local<date '1900-01-01'
    or nascimento_local>(select (statement_timestamp() at time zone c.fuso_iana)::date from public.campus c where c.campus_id=campus) then
    raise exception 'Verifique data, origem e primeira visita' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('connect_acolher',op,cmd);
  if id is not null then return op; end if;
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
  values(campus,nome_normal,ficha->>'sexo',nascimento_local,cel,btrim(ficha->>'cidade'),btrim(ficha->>'bairro'),ficha->>'classificacao',ficha->>'intencao')
  on conflict (campus_id,lower(nome),nascimento,telefone) do nothing returning contato_id into id;
  if id is null then
    select c.contato_id into strict id from genesis_private.connect_contatos c where c.campus_id=campus
      and lower(c.nome)=lower(nome_normal) and c.nascimento=nascimento_local and c.telefone=cel;
  end if;
  insert into genesis_private.connect_historico(contato_id,tipo,autor,dados)
    values(id,'acolhimento',genesis_private.ator(),jsonb_build_object('canal',canal,'primeira_visita',ficha->'primeira_visita',
      'classificacao_informada',ficha->>'classificacao','intencao_informada',ficha->>'intencao'));
  perform genesis_private.auditar('connect_acolher',op,cmd,'connect_contato',id,campus,null);
  -- The operator does not receive identifiers for other members' contacts.
  return op;
end $$;

create function public.connect_atribuir(op uuid, campus uuid, contatos uuid[], responsavel uuid) returns uuid
language plpgsql security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p);
  id uuid; contato genesis_private.connect_contatos%rowtype; cmd jsonb:=jsonb_build_array(campus,contatos,responsavel);
begin
  if p is null or papel is null or papel not in ('lider','auxiliar') then
    raise exception 'Distribuição indisponível' using errcode='42501';
  end if;
  if cardinality(contatos) is null or cardinality(contatos) not between 1 and 100 or array_position(contatos,null) is not null then
    raise exception 'Selecione entre 1 e 100 contatos' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('connect_atribuir',op,cmd);
  if id is not null then return id; end if;
  if genesis_private.connect_papel(campus,responsavel) is null then
    raise exception 'Selecione integrante ativo neste campus' using errcode='42501';
  end if;
  for id in select distinct t.id from unnest(contatos) as t(id) order by t.id loop
    select * into contato from genesis_private.connect_contatos c where c.campus_id=campus and c.contato_id=id for update;
    if not found or contato.encerrado_em is not null then
      raise exception 'Um dos contatos está indisponível para atribuição' using errcode='42501';
    end if;
    if contato.responsavel is distinct from responsavel then
      update genesis_private.connect_contatos c set responsavel=connect_atribuir.responsavel,versao=c.versao+1 where c.contato_id=id;
      insert into genesis_private.connect_historico(contato_id,tipo,autor,dados)
        values(id,'atribuicao',genesis_private.ator(),jsonb_build_object('anterior',contato.responsavel,'novo',responsavel));
    end if;
  end loop;
  perform genesis_private.auditar('connect_atribuir',op,cmd,'connect_contato',op,campus,null);
  return op;
end $$;

create function public.connect_detalhes(campus uuid, alvo uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p);
begin
  if p is null or papel is null or not exists (
    select 1 from genesis_private.connect_contatos c where c.campus_id=campus and c.contato_id=alvo
    and (papel in ('lider','auxiliar') or c.responsavel=p)
  ) then raise exception 'Contato indisponível' using errcode='42501'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('tipo',h.tipo,'data',h.registrado_em,'dados',h.dados,'autor',pessoa.nome) order by h.registrado_em desc,h.evento_id)
    from genesis_private.connect_historico h left join genesis_private.usuarios u on u.usuario_id=h.autor
    left join public.pessoas pessoa on pessoa.pessoa_id=u.pessoa_id where h.contato_id=alvo
  ),'[]'::jsonb);
end $$;

create function public.connect_acompanhar(op uuid, campus uuid, alvo uuid, versao integer, acao text, dados jsonb) returns uuid
language plpgsql security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p);
  id uuid; c genesis_private.connect_contatos%rowtype; agora timestamptz:=statement_timestamp();
  cmd jsonb:=jsonb_build_array(campus,alvo,versao,acao,dados); evento jsonb;
  motivo_novo text:=dados->>'motivo'; dias integer; vinculo uuid; canal text:=dados->>'canal'; resultado text:=dados->>'resultado';
begin
  if p is null or papel is null then raise exception 'Acompanhamento indisponível' using errcode='42501'; end if;
  id:=genesis_private.iniciar('connect_acompanhar',op,cmd);
  if id is not null then return id; end if;
  select * into c from genesis_private.connect_contatos t where t.campus_id=campus and t.contato_id=alvo for update;
  if not found or (papel='integrante' and c.responsavel is distinct from p) then
    raise exception 'Contato indisponível' using errcode='42501';
  end if;
  if c.versao is distinct from versao then raise exception 'Registro atualizado. Reabra o contato.' using errcode='40001'; end if;
  if acao is null or not (acao in ('contato','revisao','encerramento','reabertura','prorrogacao','vinculacao')) then
    raise exception 'Ação inválida' using errcode='22023';
  end if;
  if (c.encerrado_em is not null and acao not in ('reabertura','vinculacao')) or
     (c.encerrado_em is null and acao='reabertura') then
    raise exception 'Ação incompatível com a situação do acompanhamento' using errcode='22023';
  end if;
  case acao
    when 'contato' then
      if canal is null or canal not in ('whatsapp','ligacao','presencial','outro')
        or resultado is null or resultado not in ('efetivo','sem_resposta')
        or char_length(coalesce(dados->>'observacao',''))>500 then
        raise exception 'Confira o canal, o resultado e a observação' using errcode='22023';
      end if;
      evento:=jsonb_build_object('canal',canal,'resultado',resultado,'observacao',nullif(btrim(dados->>'observacao'),''));
    when 'revisao' then
      evento:=jsonb_build_object('classificacao_anterior',c.classificacao,'intencao_anterior',c.intencao,
          'classificacao',dados->>'classificacao','intencao',dados->>'intencao');
      update genesis_private.connect_contatos t set classificacao=dados->>'classificacao',intencao=dados->>'intencao' where t.contato_id=alvo;
    when 'encerramento' then
      if motivo_novo is null or motivo_novo not in ('integrado','sem_integracao','sem_retorno','nao_deseja','outro') then
        raise exception 'Selecione o motivo de encerramento' using errcode='22023';
      end if;
      evento:=jsonb_build_object('motivo',motivo_novo);
      update genesis_private.connect_contatos t set encerrado_em=agora,motivo=motivo_novo where t.contato_id=alvo;
    when 'reabertura' then
      evento:=jsonb_build_object('encerrado_em',c.encerrado_em,'motivo_anterior',c.motivo);
      update genesis_private.connect_contatos t set iniciado_em=agora,prazo_em=agora+interval '21 days',encerrado_em=null,motivo=null
        where t.contato_id=alvo;
    when 'prorrogacao' then
      dias:=(dados->>'dias')::integer;
      if dias is null or dias<1 then raise exception 'Informe os dias de prorrogação' using errcode='22023'; end if;
      evento:=jsonb_build_object('prazo_anterior',c.prazo_em,'dias',dias);
      update genesis_private.connect_contatos t set prazo_em=greatest(t.prazo_em,agora)+make_interval(days=>dias) where t.contato_id=alvo;
    when 'vinculacao' then
      vinculo:=(dados->>'pessoa')::uuid;
      if papel not in ('lider','auxiliar') or not genesis_private.pessoas_admin(campus)
        or c.pessoa_id is not null or not genesis_private.gc_genesiano(vinculo,campus)
        or not exists(select 1 from public.pessoas x join genesis_private.cadastro_pessoal d using(pessoa_id)
          where x.pessoa_id=vinculo and lower(regexp_replace(btrim(x.nome),'[[:space:]]+',' ','g'))=lower(c.nome)
          and d.nascimento=c.nascimento and c.telefone in (regexp_replace(d.whatsapp,'[^0-9]','','g'), regexp_replace(d.telefone_alternativo,'[^0-9]','','g'))) then
        raise exception 'Vínculo indisponível. Confira os dados na ficha autorizada.' using errcode='42501';
      end if;
      evento:=jsonb_build_object('pessoa',vinculo);
      update genesis_private.connect_contatos t set pessoa_id=vinculo where t.contato_id=alvo;
  end case;
  update genesis_private.connect_contatos t set versao=t.versao+1 where t.contato_id=alvo;
  insert into genesis_private.connect_historico(contato_id,tipo,autor,dados) values(alvo,acao,genesis_private.ator(),evento);
  perform genesis_private.auditar('connect_acompanhar',op,cmd,'connect_contato',alvo,campus,null);
  return alvo;
end $$;

revoke all on function genesis_private.connect_pessoa(),genesis_private.connect_papel(uuid,uuid),
 public.connect_contexto(),public.connect_equipe_definir(uuid,uuid,uuid,text),public.connect_painel(uuid),
 public.connect_acolher(uuid,uuid,jsonb),public.connect_atribuir(uuid,uuid,uuid[],uuid),
 public.connect_detalhes(uuid,uuid),public.connect_acompanhar(uuid,uuid,uuid,integer,text,jsonb)
 from public,anon,authenticated,service_role;
grant execute on function public.connect_contexto(),public.connect_equipe_definir(uuid,uuid,uuid,text),public.connect_painel(uuid),
 public.connect_acolher(uuid,uuid,jsonb),public.connect_atribuir(uuid,uuid,uuid[],uuid),
 public.connect_detalhes(uuid,uuid),public.connect_acompanhar(uuid,uuid,uuid,integer,text,jsonb)
 to authenticated;

CREATE OR REPLACE FUNCTION genesis_private.sessao_elegivel_para_modo()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
     or exists(select 1 from genesis_private.connect_equipe e
       where e.pessoa_id=u.pessoa_id and e.fim_em is null and e.inicio_em<=statement_timestamp()
       and genesis_private.gc_genesiano(u.pessoa_id,e.campus_id))
     or exists(select 1 from genesis_private.voluntario_designacoes a
       join genesis_private.voluntario_servicos v using(ocorrencia)
       where v.publicado and a.pessoa=u.pessoa_id
         and genesis_private.voluntario_elegivel(u.pessoa_id,v.campus_id,v.dia))
   )
$function$;
