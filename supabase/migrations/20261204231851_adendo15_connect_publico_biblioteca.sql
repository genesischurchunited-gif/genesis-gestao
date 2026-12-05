-- Adendo 15 · Etapa 02 do Connect (A15-02, A15-03, A15-04, A15-05, A15-07, A15-08, A15-09, A15-22).
-- Formulário público "Queremos te conhecer" sem login, com aviso de privacidade versionado, limitação de abuso,
-- deduplicação sem enumeração e proteção de menores; ciência da liderança; biblioteca de modelos; indicadores e
-- exportação nominal com 2FA (A09 §2, grupo 3). Reversão: docs/homologacao-adendo-15-rc3.md.

-- 1. Aviso de privacidade do cadastro inicial: documento próprio, distinto do Termo do Genesiano (A01 §30).
alter table genesis_private.termos_lgpd drop constraint termos_lgpd_finalidade_check;
alter table genesis_private.termos_lgpd add constraint termos_lgpd_finalidade_check
  check (finalidade in ('sistema','genesiano','connect_cadastro_inicial'));

-- 2. Configuração pública por campus. Instagram é a configuração institucional única por campus (A15-02).
create table genesis_private.connect_publico (
  campus_id uuid primary key references public.campus,
  ativo boolean not null default false,
  instagram text check (instagram is null or instagram ~ '^https://(www\.)?instagram\.com/[A-Za-z0-9._]{1,30}/?$'),
  atualizado_em timestamptz not null default statement_timestamp(),
  atualizado_por uuid not null references genesis_private.usuarios
);
alter table genesis_private.connect_publico enable row level security;
revoke all on genesis_private.connect_publico from public,anon,authenticated,service_role;

-- 3. Limitação de abuso. Chave = hash diário do endereço de rede e do campus: não guarda IP.
create table genesis_private.connect_publico_limites (
  chave bytea not null,
  janela timestamptz not null,
  total integer not null default 1,
  primary key (chave,janela)
);
alter table genesis_private.connect_publico_limites enable row level security;
revoke all on genesis_private.connect_publico_limites from public,anon,authenticated,service_role;

-- 4. Histórico: ciência da liderança (A15-08).
alter table genesis_private.connect_historico drop constraint connect_historico_tipo_check;
alter table genesis_private.connect_historico add constraint connect_historico_tipo_check check (tipo in
  ('acolhimento','atribuicao','contato','revisao','encerramento','reabertura','prorrogacao','vinculacao','ciencia'));

-- 5. Biblioteca United + local (A15-09). campus_id nulo = modelo global United (somente leitura para o campus).
create table genesis_private.connect_modelos (
  modelo_id uuid primary key default gen_random_uuid(),
  campus_id uuid references public.campus,
  categoria text not null check (categoria in ('novo_convertido','filho_prodigo','visitante','nao_enturmado','geral')),
  tipo text not null check (tipo in ('mensagem','video','orientacao','link')),
  titulo text not null check (char_length(btrim(titulo)) between 3 and 120),
  conteudo text check (conteudo is null or char_length(conteudo)<=2000),
  url text check (url is null or url ~ '^https://[^[:space:]]{4,500}$'),
  ativo boolean not null default true,
  versao integer not null default 1,
  atualizado_em timestamptz not null default statement_timestamp(),
  atualizado_por uuid not null references genesis_private.usuarios,
  check (tipo<>'mensagem' or conteudo is not null),
  check (tipo not in ('video','link') or url is not null)
);
create index connect_modelos_campus on genesis_private.connect_modelos(campus_id,categoria) where ativo;
alter table genesis_private.connect_modelos enable row level security;
revoke all on genesis_private.connect_modelos from public,anon,authenticated,service_role;

create function genesis_private.connect_idioma(campus uuid) returns text
language sql stable security definer set search_path='' as $$
  select case when c.pais in ('AR','PY') then 'es' else 'pt' end
  from public.campus c where c.campus_id=campus
$$;

create function genesis_private.connect_aviso(campus uuid) returns genesis_private.termos_lgpd
language sql stable security definer set search_path='' as $$
  select t.* from genesis_private.termos_lgpd t
  where t.finalidade='connect_cadastro_inicial' and t.idioma=genesis_private.connect_idioma(campus)
    and t.publicado_em<=statement_timestamp()
  order by t.publicado_em desc,t.termo_id limit 1
$$;

-- 6. Leitura pública mínima: nome do campus, disponibilidade, aviso vigente e Instagram. Não lista pessoas.
create function public.connect_publico_config(codigo_campus text) returns jsonb
language sql stable security definer set search_path='' as $$
  select jsonb_build_object('nome',c.nome,'idioma',genesis_private.connect_idioma(c.campus_id),
    'ativo',coalesce(p.ativo,false) and a.termo_id is not null,
    'instagram',p.instagram,
    'aviso',case when a.termo_id is null then null else jsonb_build_object('id',a.termo_id,'versao',a.versao,'conteudo',a.conteudo) end)
  from public.campus c
  left join genesis_private.connect_publico p on p.campus_id=c.campus_id
  left join lateral (select * from genesis_private.connect_aviso(c.campus_id)) a on true
  where c.codigo=codigo_campus and c.ativo
$$;

create function genesis_private.connect_rede() returns text
language sql stable security definer set search_path='' as $$
  select coalesce(nullif(h->>'cf-connecting-ip',''),nullif(btrim(split_part(h->>'x-forwarded-for',',',1)),''),'desconhecido')
  from (select coalesce(nullif(current_setting('request.headers',true),''),'{}')::jsonb h) x
$$;

-- 7. Envio público. Resposta idêntica para cadastro novo e retorno: não revela a existência de registros (A15-05).
create function public.connect_publico_enviar(codigo_campus text, ficha jsonb) returns jsonb
language plpgsql volatile security definer set search_path='' as $$
declare
  c public.campus%rowtype; aviso genesis_private.termos_lgpd; id uuid; janela timestamptz:=date_trunc('hour',statement_timestamp());
  usados integer; campus_total integer; hoje date; nascimento_local date; menor boolean;
  nome_normal text:=regexp_replace(btrim(coalesce(ficha->>'nome','')),'[[:space:]]+',' ','g');
  cel text:=regexp_replace(coalesce(ficha->>'telefone',''),'[^0-9]','','g');
  canal text:=coalesce(ficha->>'origem','recepcao');
  resposta constant jsonb:=jsonb_build_object('recebido',true);
begin
  select * into c from public.campus x where x.codigo=codigo_campus and x.ativo;
  if not found or not coalesce((select p.ativo from genesis_private.connect_publico p where p.campus_id=c.campus_id),false) then
    raise exception 'Cadastro indisponível neste campus' using errcode='42501';
  end if;
  aviso:=genesis_private.connect_aviso(c.campus_id);
  if aviso.termo_id is null then raise exception 'Cadastro indisponível neste campus' using errcode='42501'; end if;
  -- Campo invisível preenchido por robôs: resposta neutra, nada é gravado.
  if coalesce(ficha->>'site','')<>'' then return resposta; end if;

  -- Limites: 6 envios por hora por rede e campus; 300 por hora por campus. Registros antigos são descartados.
  delete from genesis_private.connect_publico_limites l where l.janela<statement_timestamp()-interval '2 days';
  insert into genesis_private.connect_publico_limites as l(chave,janela)
    values(sha256(convert_to(genesis_private.connect_rede()||'|'||c.campus_id||'|'||current_date,'UTF8')),janela)
    on conflict (chave,janela) do update set total=l.total+1 returning l.total into usados;
  insert into genesis_private.connect_publico_limites as l(chave,janela)
    values(sha256(convert_to('campus|'||c.campus_id,'UTF8')),janela)
    on conflict (chave,janela) do update set total=l.total+1 returning l.total into campus_total;
  if usados>6 or campus_total>300 then
    raise exception 'Muitos envios em sequência. Tente novamente mais tarde.' using errcode='54000';
  end if;

  hoje:=(statement_timestamp() at time zone c.fuso_iana)::date;
  begin nascimento_local:=(ficha->>'nascimento')::date; exception when others then nascimento_local:=null; end;
  if char_length(nome_normal) not between 3 and 160 or nome_normal !~ '[[:alpha:]].*[[:space:]].*[[:alpha:]]'
    or coalesce(ficha->>'sexo','') not in ('masculino','feminino')
    or nascimento_local is null or nascimento_local<date '1900-01-01' or nascimento_local>hoje
    or cel !~ '^[0-9]{8,15}$'
    or char_length(btrim(coalesce(ficha->>'cidade',''))) not between 1 and 100
    or char_length(btrim(coalesce(ficha->>'bairro',''))) not between 1 and 100
    or jsonb_typeof(ficha->'primeira_visita') is distinct from 'boolean'
    or coalesce(ficha->>'classificacao','') not in ('novo_convertido','filho_prodigo','visitante','nao_enturmado')
    or coalesce(ficha->>'intencao','') not in ('integrar','visitando','indeciso')
    or canal not in ('recepcao','sala_pastoral','connect','outro')
    or char_length(coalesce(ficha->>'celebracao',''))>80 then
    raise exception 'Confira os dados informados' using errcode='22023';
  end if;
  if (ficha->>'aviso')::uuid is distinct from aviso.termo_id or (ficha->>'ciente') is distinct from 'true' then
    raise exception 'Confirme a leitura do aviso de privacidade vigente' using errcode='22023';
  end if;
  menor:=nascimento_local>(hoje-interval '18 years')::date;
  if menor and (ficha->>'responsavel_ciente') is distinct from 'true' then
    raise exception 'Para menores de 18 anos, confirme a ciência do responsável legal' using errcode='22023';
  end if;

  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
  values(c.campus_id,nome_normal,ficha->>'sexo',nascimento_local,cel,btrim(ficha->>'cidade'),btrim(ficha->>'bairro'),
    ficha->>'classificacao',ficha->>'intencao')
  on conflict (campus_id,lower(nome),nascimento,telefone) do nothing returning contato_id into id;
  if id is null then
    -- Retorno: preserva identidade e histórico; não sobrescreve dados revisados pela equipe.
    select x.contato_id into strict id from genesis_private.connect_contatos x where x.campus_id=c.campus_id
      and lower(x.nome)=lower(nome_normal) and x.nascimento=nascimento_local and x.telefone=cel;
  end if;
  insert into genesis_private.connect_historico(contato_id,tipo,autor,dados)
  values(id,'acolhimento',null,jsonb_strip_nulls(jsonb_build_object('canal',canal,'autoatendimento',true,
    'primeira_visita',ficha->'primeira_visita','classificacao_informada',ficha->>'classificacao',
    'intencao_informada',ficha->>'intencao','celebracao',nullif(btrim(ficha->>'celebracao'),''),
    'aviso',aviso.termo_id,'aviso_versao',aviso.versao,'menor',menor,
    'responsavel_ciente',case when menor then true end)));
  -- Sem ator autenticado: o rastro é o evento de acolhimento com autoatendimento=true e autor nulo (não se inventa operador).
  return resposta;
end $$;

-- 8. Configuração do formulário pela liderança do Connect ou administração do campus.
create function public.connect_publico_definir(op uuid, campus uuid, ativo boolean, instagram text) returns uuid
language plpgsql security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); cmd jsonb:=jsonb_build_array(campus,ativo,instagram); id uuid;
begin
  if p is null or not (genesis_private.connect_papel(campus,p)='lider' or genesis_private.pessoas_admin(campus)) then
    raise exception 'Configuração indisponível' using errcode='42501';
  end if;
  if ativo is null then raise exception 'Informe a situação do formulário' using errcode='22023'; end if;
  id:=genesis_private.iniciar('connect_publico_definir',op,cmd);
  if id is not null then return id; end if;
  if ativo and (genesis_private.connect_aviso(campus)).termo_id is null then
    raise exception 'Publique o aviso de privacidade validado antes de ativar o formulário' using errcode='22023';
  end if;
  insert into genesis_private.connect_publico(campus_id,ativo,instagram,atualizado_por)
  values(campus,ativo,nullif(btrim(instagram),''),genesis_private.ator())
  on conflict (campus_id) do update set ativo=excluded.ativo,instagram=excluded.instagram,
    atualizado_em=statement_timestamp(),atualizado_por=excluded.atualizado_por;
  perform genesis_private.auditar('connect_publico_definir',op,cmd,'connect_publico',campus,campus,null);
  return campus;
end $$;

-- 9. Biblioteca: leitura pela equipe ativa; edição dos modelos locais pela liderança (líder e auxiliar).
create function public.connect_modelos(campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa();
begin
  if p is null or genesis_private.connect_papel(campus,p) is null then
    raise exception 'Biblioteca indisponível' using errcode='42501';
  end if;
  return jsonb_build_object('instagram',(select x.instagram from genesis_private.connect_publico x where x.campus_id=campus),
    'modelos',coalesce((select jsonb_agg(jsonb_build_object('id',m.modelo_id,'global',m.campus_id is null,'categoria',m.categoria,
      'tipo',m.tipo,'titulo',m.titulo,'conteudo',m.conteudo,'url',m.url,'versao',m.versao) order by m.campus_id nulls first,m.categoria,m.titulo)
    from genesis_private.connect_modelos m where m.ativo and (m.campus_id is null or m.campus_id=campus)),'[]'::jsonb));
end $$;

create function public.connect_modelo_salvar(op uuid, campus uuid, modelo uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); cmd jsonb:=jsonb_build_array(campus,modelo,dados); id uuid;
  atual genesis_private.connect_modelos%rowtype;
begin
  if p is null or coalesce(genesis_private.connect_papel(campus,p),'') not in ('lider','auxiliar') then
    raise exception 'Biblioteca indisponível para edição' using errcode='42501';
  end if;
  id:=genesis_private.iniciar('connect_modelo_salvar',op,cmd);
  if id is not null then return id; end if;
  if modelo is null then
    insert into genesis_private.connect_modelos(campus_id,categoria,tipo,titulo,conteudo,url,atualizado_por)
    values(campus,dados->>'categoria',dados->>'tipo',btrim(dados->>'titulo'),nullif(btrim(dados->>'conteudo'),''),
      nullif(btrim(dados->>'url'),''),genesis_private.ator()) returning modelo_id into id;
  else
    select * into atual from genesis_private.connect_modelos m where m.modelo_id=modelo for update;
    -- Modelos globais (United) não são alterados unilateralmente pelo campus.
    if not found or atual.campus_id is distinct from campus then
      raise exception 'Modelo indisponível para edição neste campus' using errcode='42501';
    end if;
    if (dados->>'versao')::integer is distinct from atual.versao then
      raise exception 'Modelo atualizado por outra pessoa. Reabra a biblioteca.' using errcode='40001';
    end if;
    update genesis_private.connect_modelos m set categoria=dados->>'categoria',tipo=dados->>'tipo',titulo=btrim(dados->>'titulo'),
      conteudo=nullif(btrim(dados->>'conteudo'),''),url=nullif(btrim(dados->>'url'),''),
      ativo=coalesce((dados->>'ativo')::boolean,true),versao=m.versao+1,atualizado_em=statement_timestamp(),
      atualizado_por=genesis_private.ator() where m.modelo_id=modelo returning modelo_id into id;
  end if;
  perform genesis_private.auditar('connect_modelo_salvar',op,cmd,'connect_modelo',id,campus,null);
  return id;
end $$;

-- 10. Acompanhamento: motivo "outro" exige detalhamento; ciência da liderança após encerramento (A15-08).
create or replace function public.connect_acompanhar(op uuid, campus uuid, alvo uuid, versao integer, acao text, dados jsonb) returns uuid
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
  if acao is null or not (acao in ('contato','revisao','encerramento','reabertura','prorrogacao','vinculacao','ciencia')) then
    raise exception 'Ação inválida' using errcode='22023';
  end if;
  if (c.encerrado_em is not null and acao not in ('reabertura','vinculacao','ciencia')) or
     (c.encerrado_em is null and acao in ('reabertura','ciencia')) then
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
      if coalesce(dados->>'classificacao','') not in ('novo_convertido','filho_prodigo','visitante','nao_enturmado')
        or coalesce(dados->>'intencao','') not in ('integrar','visitando','indeciso') then
        raise exception 'Selecione classificação e intenção válidas' using errcode='22023';
      end if;
      evento:=jsonb_build_object('classificacao_anterior',c.classificacao,'intencao_anterior',c.intencao,
          'classificacao',dados->>'classificacao','intencao',dados->>'intencao');
      update genesis_private.connect_contatos t set classificacao=dados->>'classificacao',intencao=dados->>'intencao' where t.contato_id=alvo;
    when 'encerramento' then
      if motivo_novo is null or motivo_novo not in ('integrado','sem_integracao','sem_retorno','nao_deseja','outro') then
        raise exception 'Selecione o motivo de encerramento' using errcode='22023';
      end if;
      if motivo_novo='outro' and char_length(btrim(coalesce(dados->>'detalhe',''))) not between 3 and 300 then
        raise exception 'Descreva o motivo do encerramento' using errcode='22023';
      end if;
      evento:=jsonb_strip_nulls(jsonb_build_object('motivo',motivo_novo,'detalhe',nullif(btrim(dados->>'detalhe'),''),'papel',papel));
      update genesis_private.connect_contatos t set encerrado_em=agora,motivo=motivo_novo where t.contato_id=alvo;
    when 'ciencia' then
      if papel not in ('lider','auxiliar') then raise exception 'Ciência reservada à liderança' using errcode='42501'; end if;
      evento:=jsonb_build_object('encerrado_em',c.encerrado_em,'motivo',c.motivo);
    when 'reabertura' then
      evento:=jsonb_build_object('encerrado_em',c.encerrado_em,'motivo_anterior',c.motivo);
      update genesis_private.connect_contatos t set iniciado_em=agora,prazo_em=agora+interval '21 days',encerrado_em=null,motivo=null
        where t.contato_id=alvo;
    when 'prorrogacao' then
      dias:=(dados->>'dias')::integer;
      if dias is null or dias not between 1 and 90 then raise exception 'Informe entre 1 e 90 dias de prorrogação' using errcode='22023'; end if;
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

-- 11. Painel com alertas calculados no servidor (A15-07): primeiro contato em 24 h, contato semanal,
-- avaliação ao fim do prazo, distribuição pendente, interesse em integrar e ciência pendente da liderança.
create function genesis_private.connect_situacao(c genesis_private.connect_contatos) returns jsonb
language sql stable security definer set search_path='' as $$
  with h as (
    select max(x.registrado_em) filter (where x.tipo='contato' and x.registrado_em>=c.iniciado_em) ultimo,
      bool_or(x.tipo='contato' and x.registrado_em>=c.iniciado_em) algum,
      max(x.registrado_em) filter (where x.tipo='encerramento') encerramento,
      max(x.registrado_em) filter (where x.tipo='ciencia') ciencia,
      (array_agg(x.dados->>'canal' order by x.registrado_em desc) filter (where x.tipo='acolhimento'))[1] origem,
      bool_or(x.tipo='acolhimento' and x.dados->>'menor'='true') menor
    from genesis_private.connect_historico x where x.contato_id=c.contato_id
  )
  select jsonb_build_object(
    'ultimo_contato',h.ultimo,'tentativa',coalesce(h.algum,false),'origem',h.origem,'menor',coalesce(h.menor,false),
    'primeiro_contato_atrasado',c.encerrado_em is null and not coalesce(h.algum,false) and statement_timestamp()>=c.iniciado_em+interval '24 hours',
    'contato_semanal_atrasado',c.encerrado_em is null and coalesce(h.algum,false) and statement_timestamp()>=h.ultimo+interval '7 days',
    'avaliar',c.encerrado_em is null and statement_timestamp()>=c.prazo_em,
    'ciencia_pendente',c.encerrado_em is not null and (h.ciencia is null or h.ciencia<h.encerramento),
    'tentativas_sem_resposta',case when c.encerrado_em is null then (select count(*) from genesis_private.connect_historico x
      where x.contato_id=c.contato_id and x.tipo='contato' and x.dados->>'conta'='true'
        and x.registrado_em>=genesis_private.connect_ancora(c.contato_id,statement_timestamp())) end,
    'encerrado_automaticamente',c.encerrado_em is not null and exists(select 1 from genesis_private.connect_historico x
      where x.contato_id=c.contato_id and x.tipo='encerramento' and x.dados->>'automatico'='true' and x.registrado_em=c.encerrado_em),
    'detalhe_motivo',case when c.encerrado_em is not null then (select x.dados->>'detalhe' from genesis_private.connect_historico x
      where x.contato_id=c.contato_id and x.tipo='encerramento' order by x.registrado_em desc limit 1) end)
  from h
$$;

create or replace function public.connect_painel(campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p); admin boolean;
begin
  admin:=genesis_private.pessoas_admin(campus);
  if p is null or (papel is null and not admin) or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Connect indisponível para este campus' using errcode='42501';
  end if;
  return jsonb_build_object('papel',papel,'admin',admin,'agora',statement_timestamp(),
    'pessoa',p,'codigo',(select c.codigo from public.campus c where c.campus_id=campus),
    'fuso',(select c.fuso_iana from public.campus c where c.campus_id=campus),
    'publico',(select jsonb_build_object('ativo',x.ativo and (genesis_private.connect_aviso(campus)).termo_id is not null,
        'configurado',x.ativo,'instagram',x.instagram) from genesis_private.connect_publico x where x.campus_id=campus),
    'aviso_publicado',(genesis_private.connect_aviso(campus)).termo_id is not null,
    'equipe',case when admin or papel in ('lider','auxiliar') then (
      select coalesce(jsonb_agg(jsonb_build_object('pessoa',x.pessoa_id,'nome',x.nome,'papel',e.papel) order by x.nome),'[]'::jsonb)
      from genesis_private.connect_equipe e join public.pessoas x using(pessoa_id)
      where e.campus_id=campus and e.fim_em is null and genesis_private.gc_genesiano(x.pessoa_id,campus)
    ) else '[]'::jsonb end,
    'contatos',coalesce((
      select jsonb_agg(jsonb_build_object('contato_id',c.contato_id,'nome',c.nome,'telefone',c.telefone,'cidade',c.cidade,
          'bairro',c.bairro,'classificacao',c.classificacao,'intencao',c.intencao,'responsavel',c.responsavel,'versao',c.versao,
          'recebido_em',c.recebido_em,'iniciado_em',c.iniciado_em,'prazo_em',c.prazo_em,'encerrado_em',c.encerrado_em,
          'motivo',c.motivo,'vinculado',c.pessoa_id is not null)||genesis_private.connect_situacao(c) order by c.recebido_em desc)
      from genesis_private.connect_contatos c
      where c.campus_id=campus and (papel in ('lider','auxiliar') or (papel='integrante' and c.responsavel=p))
    ),'[]'::jsonb));
end $$;

-- 12. Indicadores institucionais agregados (sem dados nominais) com filtros de período, categoria e origem.
create function public.connect_indicadores(campus uuid, de date, ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p); fuso text;
begin
  if p is null or not (coalesce(papel,'') in ('lider','auxiliar') or genesis_private.pessoas_admin(campus)) then
    raise exception 'Indicadores indisponíveis' using errcode='42501';
  end if;
  if de is null or ate is null or ate<de or ate-de>731 then raise exception 'Informe um período de até dois anos' using errcode='22023'; end if;
  select c.fuso_iana into fuso from public.campus c where c.campus_id=campus;
  return (
    with base as (
      select c.*, genesis_private.connect_situacao(c) s from genesis_private.connect_contatos c
      where c.campus_id=campus and (c.recebido_em at time zone fuso)::date between de and ate
    ), enc as (
      select e.resultado,e.concluido_em,e.recebido_em from genesis_private.connect_encaminhamentos_gc e join base b using(contato_id)
    )
    select jsonb_build_object(
      'total',(select count(*) from base),
      'por_categoria',(select coalesce(jsonb_object_agg(k,v),'{}') from (select classificacao k,count(*) v from base group by 1) x),
      'por_intencao',(select coalesce(jsonb_object_agg(k,v),'{}') from (select intencao k,count(*) v from base group by 1) x),
      'por_origem',(select coalesce(jsonb_object_agg(coalesce(k,'sem_origem'),v),'{}') from (select s->>'origem' k,count(*) v from base group by 1) x),
      'por_motivo',(select coalesce(jsonb_object_agg(k,v),'{}') from (select motivo k,count(*) v from base where motivo is not null group by 1) x),
      'em_acompanhamento',(select count(*) from base where encerrado_em is null),
      'sem_responsavel',(select count(*) from base where encerrado_em is null and responsavel is null),
      'atrasados',(select count(*) from base where (s->>'primeiro_contato_atrasado')::boolean or (s->>'contato_semanal_atrasado')::boolean),
      'gc_encaminhados',(select count(*) from enc),'gc_conectados',(select count(*) from enc where resultado='conectado'),
      'vinculados_cadastro',(select count(*) from base where pessoa_id is not null),
      'por_responsavel',case when papel in ('lider','auxiliar') then (select coalesce(jsonb_agg(jsonb_build_object('nome',x.nome,
          'contatos',r.total,'abertos',r.abertos,'pendencias',r.pendencias) order by x.nome),'[]')
        from (select responsavel,count(*) total,count(*) filter (where encerrado_em is null) abertos,
            count(*) filter (where (s->>'primeiro_contato_atrasado')::boolean or (s->>'contato_semanal_atrasado')::boolean) pendencias
          from base where responsavel is not null group by 1) r join public.pessoas x on x.pessoa_id=r.responsavel) else '[]' end)
  );
end $$;

-- 13. Exportação nominal minimizada (sem telefone, nascimento ou observações): exige 2FA recente (A09 §2, grupo 3).
create function public.connect_exportar(campus uuid, de date, ate date) returns jsonb
language plpgsql volatile security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p); fuso text; linhas jsonb;
begin
  if p is null or coalesce(papel,'') not in ('lider','auxiliar') then raise exception 'Exportação indisponível' using errcode='42501'; end if;
  if de is null or ate is null or ate<de or ate-de>731 then raise exception 'Informe um período de até dois anos' using errcode='22023'; end if;
  perform genesis_private.exigir_totp_recente();
  select c.fuso_iana into fuso from public.campus c where c.campus_id=campus;
  select coalesce(jsonb_agg(jsonb_build_object('nome',c.nome,'recebido',(c.recebido_em at time zone fuso)::date,
      'classificacao',c.classificacao,'intencao',c.intencao,'bairro',c.bairro,'responsavel',r.nome,
      'situacao',case when c.encerrado_em is null then 'em_acompanhamento' else 'encerrado' end,'motivo',c.motivo)
    order by c.recebido_em),'[]') into linhas
  from genesis_private.connect_contatos c left join public.pessoas r on r.pessoa_id=c.responsavel
  where c.campus_id=campus and (c.recebido_em at time zone fuso)::date between de and ate;
  insert into genesis_private.eventos_auditoria(ator_usuario_id,acao,operacao_id,hash_comando,entidade,registro_id,campus_id,detalhes)
  values(genesis_private.ator(),'connect_exportar',gen_random_uuid(),sha256(convert_to(jsonb_build_array(campus,de,ate)::text,'UTF8')),
    'connect_exportacao',campus,campus,jsonb_build_object('de',de,'ate',ate,'linhas',jsonb_array_length(linhas)));
  return linhas;
end $$;

revoke all on function genesis_private.connect_idioma(uuid),genesis_private.connect_aviso(uuid),genesis_private.connect_rede(),
  genesis_private.connect_situacao(genesis_private.connect_contatos),
  public.connect_publico_config(text),public.connect_publico_enviar(text,jsonb),public.connect_publico_definir(uuid,uuid,boolean,text),
  public.connect_modelos(uuid),public.connect_modelo_salvar(uuid,uuid,uuid,jsonb),public.connect_indicadores(uuid,date,date),
  public.connect_exportar(uuid,date,date) from public,anon,authenticated,service_role;
grant execute on function public.connect_publico_config(text),public.connect_publico_enviar(text,jsonb) to anon,authenticated;
grant execute on function public.connect_publico_definir(uuid,uuid,boolean,text),public.connect_modelos(uuid),
  public.connect_modelo_salvar(uuid,uuid,uuid,jsonb),public.connect_indicadores(uuid,date,date),public.connect_exportar(uuid,date,date)
  to authenticated;

-- 14. Alerta de revisão de processo (A03/A08).
insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
select v.codigo,v.processo,v.alteracao,'Adendo 15 · Connect','0.5.8-rc.2','0.5.8-rc.3','A designar',date '2026-12-05'
from (values
  ('connect-cadastro-publico','Acolhimento e registro inicial do Connect','Formulário público por link/QR, aviso de privacidade versionado, menores com ciência do responsável e deduplicação sem exposição.'),
  ('connect-acompanhamento','Acompanhamento do Connect','Alertas de 24 h, contato semanal e avaliação; ciência da liderança nos encerramentos; motivo Outro com detalhamento.')
) v(codigo,processo,alteracao)
where not exists(select 1 from genesis_private.impactos_processos i where i.regra_codigo=v.codigo and i.nova_versao='0.5.8-rc.3');
