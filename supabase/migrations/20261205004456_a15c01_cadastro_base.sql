-- A15-C01-R001 a R006 · Cadastro Base institucional por campus.
-- Reaproveita campus, tipos_culto (horários), igrejas_espacos (espaços) e o Instagram já configurado no Connect.
-- Contribuições: sem 2FA nas suas alterações (ARQ-04), histórico antes/depois e alerta interno a pastor responsável e Tesouraria.

create table genesis_private.campus_responsaveis(
  designacao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  funcao text not null check (funcao in ('pastor_responsavel','tesouraria')),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz check (fim_em is null or fim_em>=inicio_em),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  encerrado_por uuid references genesis_private.usuarios(usuario_id)
);
create unique index campus_responsaveis_ativa on genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao) where fim_em is null;

create table genesis_private.campus_dados(
  campus_id uuid primary key references public.campus(campus_id),
  endereco text check (endereco is null or char_length(endereco) between 3 and 200),
  bairro text check (bairro is null or char_length(bairro) between 2 and 100),
  cidade text check (cidade is null or char_length(cidade) between 2 and 100),
  cep text check (cep is null or cep ~ '^[0-9A-Za-z -]{3,12}$'),
  versao integer not null default 1,
  atualizado_em timestamptz not null default statement_timestamp(),
  atualizado_por uuid not null references genesis_private.usuarios(usuario_id)
);

create table genesis_private.campus_redes(
  rede_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  plataforma text not null check (plataforma in ('instagram','youtube','facebook','tiktok','x','site','outra')),
  rotulo text check (rotulo is null or char_length(btrim(rotulo)) between 2 and 40),
  url text not null check (url ~ '^https://[^[:space:]]{4,300}$'),
  ativo boolean not null default true,
  versao integer not null default 1,
  atualizado_em timestamptz not null default statement_timestamp(),
  atualizado_por uuid not null references genesis_private.usuarios(usuario_id),
  check (plataforma<>'outra' or rotulo is not null)
);

create table genesis_private.campus_canais(
  canal_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  nome text not null check (char_length(btrim(nome)) between 2 and 60),
  finalidade text not null check (finalidade in ('secretaria','connect','atendimento_pastoral','outro')),
  telefone text not null check (telefone ~ '^[0-9]{10,15}$'),
  ativo boolean not null default true,
  versao integer not null default 1,
  atualizado_em timestamptz not null default statement_timestamp(),
  atualizado_por uuid not null references genesis_private.usuarios(usuario_id)
);

create table genesis_private.campus_contribuicoes(
  contribuicao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  modalidade text not null check (modalidade in ('pix','conta')),
  finalidade text not null check (char_length(btrim(finalidade)) between 2 and 80),
  titular text not null check (char_length(btrim(titular)) between 2 and 120),
  pix_tipo text check (pix_tipo in ('cpf','cnpj','email','telefone','aleatoria')),
  pix_chave text check (pix_chave is null or char_length(pix_chave) between 4 and 120),
  banco text check (banco is null or char_length(btrim(banco)) between 2 and 80),
  agencia text check (agencia is null or agencia ~ '^[0-9A-Za-z-]{1,12}$'),
  conta text check (conta is null or conta ~ '^[0-9A-Za-z-]{1,20}$'),
  tipo_conta text check (tipo_conta in ('corrente','poupanca')),
  divulgar boolean not null default true,
  ativo boolean not null default true,
  versao integer not null default 1,
  atualizado_em timestamptz not null default statement_timestamp(),
  atualizado_por uuid not null references genesis_private.usuarios(usuario_id),
  check ((modalidade='pix' and pix_tipo is not null and pix_chave is not null and banco is null and agencia is null and conta is null and tipo_conta is null)
      or (modalidade='conta' and pix_tipo is null and pix_chave is null and banco is not null and agencia is not null and conta is not null and tipo_conta is not null))
);

create table genesis_private.campus_contribuicoes_historico(
  evento_id uuid primary key default gen_random_uuid(),
  contribuicao_id uuid not null references genesis_private.campus_contribuicoes(contribuicao_id),
  campus_id uuid not null references public.campus(campus_id),
  ator uuid not null references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default statement_timestamp(),
  acao text not null check (acao in ('criacao','alteracao','inativacao','reativacao')),
  antes jsonb,
  depois jsonb not null
);

-- Alertas internos (A15-02: sem e-mail operacional; preparado para futuro aplicativo).
create table genesis_private.alertas_internos(
  alerta_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  tipo text not null check (tipo in ('contribuicao_alterada')),
  titulo text not null check (char_length(titulo) between 3 and 160),
  dados jsonb not null default '{}'::jsonb,
  criado_em timestamptz not null default statement_timestamp(),
  lido_em timestamptz
);
create index alertas_internos_pessoa on genesis_private.alertas_internos(pessoa_id,lido_em,criado_em desc);

do $$ declare t text; begin
  foreach t in array array['campus_responsaveis','campus_dados','campus_redes','campus_canais','campus_contribuicoes','campus_contribuicoes_historico','alertas_internos'] loop
    execute format('alter table genesis_private.%I enable row level security',t);
    execute format('revoke all on genesis_private.%I from public,anon,authenticated,service_role',t);
  end loop;
end $$;

-- O Instagram configurado no Connect passa a residir no Cadastro Base (ARQ-02), sem duplicidade.
insert into genesis_private.campus_redes(campus_id,plataforma,url,atualizado_por)
select p.campus_id,'instagram',p.instagram,p.atualizado_por from genesis_private.connect_publico p
where p.instagram is not null and p.atualizado_por is not null
  and not exists(select 1 from genesis_private.campus_redes r where r.campus_id=p.campus_id and r.plataforma='instagram');

-- Pessoa do usuário atual em qualquer modo (Genesiano ou Gestão).
create function genesis_private.base_pessoa() returns uuid
language sql stable security definer set search_path to '' as $$
  select u.pessoa_id from genesis_private.usuarios u where u.usuario_id=genesis_private.ator()
$$;

create function genesis_private.base_funcao(campus uuid, funcao text) returns boolean
language sql stable security definer set search_path to '' as $$
  select genesis_private.connect_pessoa() is not null and exists(select 1 from genesis_private.campus_responsaveis r
    where r.campus_id=campus and r.funcao=base_funcao.funcao and r.pessoa_id=genesis_private.connect_pessoa()
      and r.fim_em is null and r.inicio_em<=statement_timestamp())
    and genesis_private.gc_genesiano(genesis_private.connect_pessoa(),campus)
$$;

create function genesis_private.base_comunicacao(campus uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select genesis_private.connect_pessoa() is not null and exists(select 1 from genesis_private.comunicacao_equipe e
    where e.campus_id=campus and e.pessoa_id=genesis_private.connect_pessoa() and e.papel='lider'
      and e.inicio<=statement_timestamp() and e.fim is null)
$$;

create function genesis_private.base_pode_redes(campus uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select genesis_private.pessoas_admin(campus) or genesis_private.base_comunicacao(campus)
$$;

create function genesis_private.base_pode_financeiro(campus uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select genesis_private.pessoas_admin(campus) or genesis_private.base_funcao(campus,'pastor_responsavel')
    or genesis_private.base_funcao(campus,'tesouraria')
$$;

-- Pendências (R002). Obrigatório só quando uma regra aprovada depende do dado:
-- Instagram (A15-02), horários de culto (catálogo de cultos/Agenda) e pastor responsável (destinatário do R006).
-- Demais itens são complementares; nenhuma modalidade financeira é exigida.
create function genesis_private.cadastro_pendencias(campus uuid) returns jsonb
language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('codigo',x.codigo,'nivel',x.nivel,'titulo',x.titulo,'destino',x.destino) order by x.ordem),'[]'::jsonb)
  from (values
    (1,'instagram','obrigatorio','Instagram institucional','redes',
      not exists(select 1 from genesis_private.campus_redes r where r.campus_id=campus and r.plataforma='instagram' and r.ativo)),
    (2,'cultos','obrigatorio','Dias e horários de culto','cultos',
      not exists(select 1 from genesis_private.tipos_culto t where t.campus_id=campus and t.ativo and t.dia_semana is not null and t.horario is not null)),
    (3,'pastor','obrigatorio','Pastor responsável','responsaveis',
      not exists(select 1 from genesis_private.campus_responsaveis r where r.campus_id=campus and r.funcao='pastor_responsavel' and r.fim_em is null)),
    (4,'endereco','complementar','Endereço do campus','dados',
      not exists(select 1 from genesis_private.campus_dados d where d.campus_id=campus and d.endereco is not null)),
    (5,'espacos','complementar','Espaços do campus','espacos',
      not exists(select 1 from genesis_private.igrejas_espacos e where e.campus_id=campus and e.ativo)),
    (6,'canais','complementar','Canal de WhatsApp institucional','canais',
      not exists(select 1 from genesis_private.campus_canais c where c.campus_id=campus and c.ativo)),
    (7,'tesouraria','complementar','Tesouraria designada','responsaveis',
      not exists(select 1 from genesis_private.campus_responsaveis r where r.campus_id=campus and r.funcao='tesouraria' and r.fim_em is null)),
    (8,'contribuicoes','complementar','Formas de contribuição','contribuicoes',
      not exists(select 1 from genesis_private.campus_contribuicoes c where c.campus_id=campus and c.ativo and c.divulgar))
  ) x(ordem,codigo,nivel,titulo,destino,pendente)
  where x.pendente
$$;

create or replace function public.cadastro_base_contexto() returns jsonb
language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(c.campus_id order by c.nome),'[]'::jsonb) from public.campus c
  where c.ativo and genesis_private.connect_pessoa() is not null
    and (genesis_private.base_pode_redes(c.campus_id) or genesis_private.base_pode_financeiro(c.campus_id))
$$;

create or replace function public.cadastro_base(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare admin boolean:=genesis_private.pessoas_admin(campus); redes boolean:=genesis_private.base_pode_redes(campus);
  fin boolean:=genesis_private.base_pode_financeiro(campus);
begin
  if genesis_private.connect_pessoa() is null or not (redes or fin) then raise exception 'Cadastro Base indisponível' using errcode='42501'; end if;
  return jsonb_build_object('permissoes',jsonb_build_object('admin',admin,'redes',redes,'financeiro',fin),
    'pendencias',genesis_private.cadastro_pendencias(campus),
    'dados',(select to_jsonb(d)-'atualizado_por'-'campus_id' from genesis_private.campus_dados d where d.campus_id=campus),
    'responsaveis',coalesce((select jsonb_agg(jsonb_build_object('pessoa',r.pessoa_id,'nome',p.nome,'funcao',r.funcao) order by r.funcao,p.nome)
      from genesis_private.campus_responsaveis r join public.pessoas p using(pessoa_id) where r.campus_id=campus and r.fim_em is null),'[]'::jsonb),
    'cultos',(select count(*) from genesis_private.tipos_culto t where t.campus_id=campus and t.ativo and t.dia_semana is not null and t.horario is not null),
    'espacos',(select count(*) from genesis_private.igrejas_espacos e where e.campus_id=campus and e.ativo),
    'redes',coalesce((select jsonb_agg(jsonb_build_object('id',r.rede_id,'plataforma',r.plataforma,'rotulo',r.rotulo,'url',r.url,'ativo',r.ativo,'versao',r.versao) order by r.ativo desc,r.plataforma)
      from genesis_private.campus_redes r where r.campus_id=campus),'[]'::jsonb),
    'canais',coalesce((select jsonb_agg(jsonb_build_object('id',c.canal_id,'nome',c.nome,'finalidade',c.finalidade,'telefone',c.telefone,'ativo',c.ativo,'versao',c.versao) order by c.ativo desc,c.nome)
      from genesis_private.campus_canais c where c.campus_id=campus),'[]'::jsonb),
    'contribuicoes',case when fin then coalesce((select jsonb_agg(to_jsonb(c)-'campus_id'-'atualizado_por' order by c.ativo desc,c.finalidade)
      from genesis_private.campus_contribuicoes c where c.campus_id=campus),'[]'::jsonb) else null end);
end $$;

create or replace function public.cadastro_pendencias_resumo() returns jsonb
language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('campus',c.campus_id,'nome',c.nome,
      'obrigatorias',(select count(*) from jsonb_array_elements(genesis_private.cadastro_pendencias(c.campus_id)) x where x->>'nivel'='obrigatorio'),
      'complementares',(select count(*) from jsonb_array_elements(genesis_private.cadastro_pendencias(c.campus_id)) x where x->>'nivel'='complementar'),
      'itens',genesis_private.cadastro_pendencias(c.campus_id)) order by c.nome),'[]'::jsonb)
  from public.campus c
  where c.ativo and genesis_private.connect_pessoa() is not null
    and (genesis_private.base_pode_redes(c.campus_id) or genesis_private.base_pode_financeiro(c.campus_id))
$$;

create or replace function public.cadastro_dados_salvar(op uuid, campus uuid, versao integer, dados jsonb) returns integer
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,versao,dados); atual integer;
begin
  if not genesis_private.pessoas_admin(campus) then raise exception 'Cadastro Base indisponível' using errcode='42501'; end if;
  if genesis_private.iniciar('cadastro_dados_salvar',op,cmd) is not null then return versao+1; end if;
  select d.versao into atual from genesis_private.campus_dados d where d.campus_id=campus for update;
  if atual is distinct from versao then raise exception 'Dados alterados por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  insert into genesis_private.campus_dados(campus_id,endereco,bairro,cidade,cep,atualizado_por)
    values(campus,nullif(btrim(dados->>'endereco'),''),nullif(btrim(dados->>'bairro'),''),nullif(btrim(dados->>'cidade'),''),nullif(btrim(dados->>'cep'),''),genesis_private.ator())
  on conflict (campus_id) do update set endereco=excluded.endereco,bairro=excluded.bairro,cidade=excluded.cidade,cep=excluded.cep,
    versao=genesis_private.campus_dados.versao+1,atualizado_em=statement_timestamp(),atualizado_por=excluded.atualizado_por
  returning genesis_private.campus_dados.versao into atual;
  perform genesis_private.auditar('cadastro_dados_salvar',op,cmd,'campus_dados',campus,campus,null);
  return atual;
end $$;

create or replace function public.cadastro_rede_salvar(op uuid, campus uuid, rede uuid, versao integer, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,rede,versao,dados); id uuid; plat text:=dados->>'plataforma'; endereco text:=btrim(coalesce(dados->>'url',''));
  host text; atual genesis_private.campus_redes;
begin
  if not genesis_private.base_pode_redes(campus) then raise exception 'Redes sociais indisponíveis' using errcode='42501'; end if;
  host:=lower(substring(endereco from '^https://([^/?#]+)'));
  if plat is null or plat not in ('instagram','youtube','facebook','tiktok','x','site','outra') or host is null
    or (plat='instagram' and host !~ '(^|\.)instagram\.com$') or (plat='youtube' and host !~ '(^|\.)(youtube\.com|youtu\.be)$')
    or (plat='facebook' and host !~ '(^|\.)(facebook\.com|fb\.com)$') or (plat='tiktok' and host !~ '(^|\.)tiktok\.com$')
    or (plat='x' and host !~ '(^|\.)(x\.com|twitter\.com)$') then
    raise exception 'Informe um endereço https válido para a plataforma' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('cadastro_rede_salvar',op,cmd);
  if id is not null then return id; end if;
  if rede is null then
    insert into genesis_private.campus_redes(campus_id,plataforma,rotulo,url,ativo,atualizado_por)
      values(campus,plat,nullif(btrim(dados->>'rotulo'),''),endereco,coalesce((dados->>'ativo')::boolean,true),genesis_private.ator()) returning rede_id into id;
  else
    select * into atual from genesis_private.campus_redes r where r.rede_id=rede and r.campus_id=campus for update;
    if not found then raise exception 'Rede não encontrada' using errcode='22023'; end if;
    if atual.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    update genesis_private.campus_redes r set plataforma=plat,rotulo=nullif(btrim(dados->>'rotulo'),''),url=endereco,
      ativo=coalesce((dados->>'ativo')::boolean,r.ativo),versao=r.versao+1,atualizado_em=statement_timestamp(),atualizado_por=genesis_private.ator()
      where r.rede_id=rede returning rede_id into id;
  end if;
  perform genesis_private.auditar('cadastro_rede_salvar',op,cmd,'campus_rede',id,campus,null);
  return id;
end $$;

create or replace function public.cadastro_canal_salvar(op uuid, campus uuid, canal uuid, versao integer, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,canal,versao,dados); id uuid; atual genesis_private.campus_canais;
  fone text:=regexp_replace(coalesce(dados->>'telefone',''),'[^0-9]','','g');
begin
  if not genesis_private.base_pode_redes(campus) then raise exception 'Canais indisponíveis' using errcode='42501'; end if;
  if fone !~ '^[0-9]{10,15}$' or coalesce(dados->>'finalidade','') not in ('secretaria','connect','atendimento_pastoral','outro')
    or char_length(btrim(coalesce(dados->>'nome','')))<2 then
    raise exception 'Informe nome, finalidade e WhatsApp com DDI e DDD' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('cadastro_canal_salvar',op,cmd);
  if id is not null then return id; end if;
  if canal is null then
    insert into genesis_private.campus_canais(campus_id,nome,finalidade,telefone,ativo,atualizado_por)
      values(campus,btrim(dados->>'nome'),dados->>'finalidade',fone,coalesce((dados->>'ativo')::boolean,true),genesis_private.ator()) returning canal_id into id;
  else
    select * into atual from genesis_private.campus_canais c where c.canal_id=canal and c.campus_id=campus for update;
    if not found then raise exception 'Canal não encontrado' using errcode='22023'; end if;
    if atual.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    update genesis_private.campus_canais c set nome=btrim(dados->>'nome'),finalidade=dados->>'finalidade',telefone=fone,
      ativo=coalesce((dados->>'ativo')::boolean,c.ativo),versao=c.versao+1,atualizado_em=statement_timestamp(),atualizado_por=genesis_private.ator()
      where c.canal_id=canal returning canal_id into id;
  end if;
  perform genesis_private.auditar('cadastro_canal_salvar',op,cmd,'campus_canal',id,campus,null);
  return id;
end $$;

-- R005/R006: sem 2FA; histórico antes/depois; alerta a pastor responsável e Tesouraria quando muda chave/conta ou situação.
create or replace function public.cadastro_contribuicao_salvar(op uuid, campus uuid, contribuicao uuid, versao integer, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,contribuicao,versao,dados); id uuid; antes jsonb; depois jsonb; acao text;
  atual genesis_private.campus_contribuicoes; m text:=dados->>'modalidade';
  sensiveis text[]:=array['modalidade','pix_tipo','pix_chave','banco','agencia','conta','tipo_conta','titular','ativo'];
begin
  if not genesis_private.base_pode_financeiro(campus) then raise exception 'Contribuições indisponíveis' using errcode='42501'; end if;
  if m is null or m not in ('pix','conta') then raise exception 'Escolha Pix ou conta' using errcode='22023'; end if;
  id:=genesis_private.iniciar('cadastro_contribuicao_salvar',op,cmd);
  if id is not null then return id; end if;
  if contribuicao is null then
    insert into genesis_private.campus_contribuicoes(campus_id,modalidade,finalidade,titular,pix_tipo,pix_chave,banco,agencia,conta,tipo_conta,divulgar,ativo,atualizado_por)
    values(campus,m,btrim(dados->>'finalidade'),btrim(dados->>'titular'),
      case when m='pix' then dados->>'pix_tipo' end,case when m='pix' then btrim(dados->>'pix_chave') end,
      case when m='conta' then btrim(dados->>'banco') end,case when m='conta' then btrim(dados->>'agencia') end,
      case when m='conta' then btrim(dados->>'conta') end,case when m='conta' then dados->>'tipo_conta' end,
      coalesce((dados->>'divulgar')::boolean,true),true,genesis_private.ator()) returning contribuicao_id into id;
    acao:='criacao';
  else
    select * into atual from genesis_private.campus_contribuicoes c where c.contribuicao_id=contribuicao and c.campus_id=campus for update;
    if not found then raise exception 'Contribuição não encontrada' using errcode='22023'; end if;
    if atual.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    antes:=to_jsonb(atual)-'campus_id'-'atualizado_por'-'atualizado_em'-'versao';
    update genesis_private.campus_contribuicoes c set modalidade=m,finalidade=btrim(dados->>'finalidade'),titular=btrim(dados->>'titular'),
      pix_tipo=case when m='pix' then dados->>'pix_tipo' end,pix_chave=case when m='pix' then btrim(dados->>'pix_chave') end,
      banco=case when m='conta' then btrim(dados->>'banco') end,agencia=case when m='conta' then btrim(dados->>'agencia') end,
      conta=case when m='conta' then btrim(dados->>'conta') end,tipo_conta=case when m='conta' then dados->>'tipo_conta' end,
      divulgar=coalesce((dados->>'divulgar')::boolean,c.divulgar),ativo=coalesce((dados->>'ativo')::boolean,c.ativo),
      versao=c.versao+1,atualizado_em=statement_timestamp(),atualizado_por=genesis_private.ator()
      where c.contribuicao_id=contribuicao returning contribuicao_id into id;
    acao:=case when atual.ativo and not coalesce((dados->>'ativo')::boolean,true) then 'inativacao'
      when not atual.ativo and coalesce((dados->>'ativo')::boolean,false) then 'reativacao' else 'alteracao' end;
  end if;
  select to_jsonb(c)-'campus_id'-'atualizado_por'-'atualizado_em'-'versao' into depois from genesis_private.campus_contribuicoes c where c.contribuicao_id=id;
  insert into genesis_private.campus_contribuicoes_historico(contribuicao_id,campus_id,ator,acao,antes,depois)
    values(id,campus,genesis_private.ator(),acao,antes,depois);
  if antes is null or exists(select 1 from unnest(sensiveis) k where antes->k is distinct from depois->k) then
    insert into genesis_private.alertas_internos(campus_id,pessoa_id,tipo,titulo,dados)
    select distinct campus,r.pessoa_id,'contribuicao_alterada',
      case acao when 'criacao' then 'Nova forma de contribuição' when 'inativacao' then 'Forma de contribuição inativada'
        when 'reativacao' then 'Forma de contribuição reativada' else 'Dados de contribuição alterados' end||' · '||depois->>'finalidade',
      jsonb_build_object('contribuicao',id,'acao',acao,'modalidade',depois->>'modalidade')
    from genesis_private.campus_responsaveis r
    where r.campus_id=campus and r.fim_em is null and r.funcao in ('pastor_responsavel','tesouraria')
      and r.pessoa_id is distinct from genesis_private.base_pessoa();
  end if;
  perform genesis_private.auditar('cadastro_contribuicao_salvar',op,cmd,'campus_contribuicao',id,campus,null);
  return id;
end $$;

create or replace function public.cadastro_contribuicoes_historico(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
begin
  if not genesis_private.base_pode_financeiro(campus) then raise exception 'Histórico indisponível' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('contribuicao',h.contribuicao_id,'acao',h.acao,'em',h.registrado_em,'ator',p.nome,'antes',h.antes,'depois',h.depois) order by h.registrado_em desc)
    from genesis_private.campus_contribuicoes_historico h join genesis_private.usuarios u on u.usuario_id=h.ator join public.pessoas p on p.pessoa_id=u.pessoa_id
    where h.campus_id=campus),'[]'::jsonb);
end $$;

-- Designação de pastor responsável e Tesouraria: concede acesso financeiro, logo mantém o 2FA das permissões administrativas (A09 §2).
create or replace function public.cadastro_responsavel_definir(op uuid, campus uuid, pessoa uuid, funcao text, ativo boolean) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,pessoa,funcao,ativo); id uuid;
begin
  if genesis_private.connect_pessoa() is null or genesis_private.connect_pessoa()=pessoa or not genesis_private.pessoas_admin(campus) then
    raise exception 'Designação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null or funcao is null or funcao not in ('pastor_responsavel','tesouraria') then
    raise exception 'Escolha uma designação válida' using errcode='22023';
  end if;
  perform genesis_private.exigir_totp_recente();
  id:=genesis_private.iniciar('cadastro_responsavel_definir',op,cmd);
  if id is not null then return id; end if;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa,campus) then raise exception 'A pessoa precisa possuir vínculo ativo neste campus' using errcode='42501'; end if;
    insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,autor) values(campus,pessoa,funcao,genesis_private.ator())
      on conflict do nothing returning designacao_id into id;
    if id is null then raise exception 'Designação já ativa' using errcode='22023'; end if;
  else
    update genesis_private.campus_responsaveis r set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
      where r.campus_id=campus and r.pessoa_id=pessoa and r.funcao=cadastro_responsavel_definir.funcao and r.fim_em is null returning designacao_id into id;
    if id is null then raise exception 'Designação ativa não encontrada' using errcode='22023'; end if;
  end if;
  perform genesis_private.auditar('cadastro_responsavel_definir',op,cmd,'campus_responsavel',id,campus,null);
  return id;
end $$;

create or replace function public.alertas_meus() returns jsonb
language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id',a.alerta_id,'campus',c.nome,'tipo',a.tipo,'titulo',a.titulo,'criado_em',a.criado_em,'lido',a.lido_em is not null) order by a.criado_em desc),'[]'::jsonb)
  from (select * from genesis_private.alertas_internos x where x.pessoa_id=genesis_private.base_pessoa() order by x.criado_em desc limit 50) a
  join public.campus c using(campus_id)
$$;

create or replace function public.alerta_marcar_lido(alerta uuid) returns boolean
language sql security definer set search_path to '' as $$
  with u as (update genesis_private.alertas_internos a set lido_em=statement_timestamp()
    where a.alerta_id=alerta and a.pessoa_id=genesis_private.base_pessoa() and a.lido_em is null returning 1)
  select exists(select 1 from u)
$$;

-- Leitura pública: somente redes e canais ativos de um campus identificado; nada é presumido sem campus.
create or replace function public.campus_publico(codigo_campus text) returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('nome',c.nome,'codigo',c.codigo,
    'redes',coalesce((select jsonb_agg(jsonb_build_object('plataforma',r.plataforma,'rotulo',r.rotulo,'url',r.url) order by r.plataforma)
      from genesis_private.campus_redes r where r.campus_id=c.campus_id and r.ativo),'[]'::jsonb),
    'canais',coalesce((select jsonb_agg(jsonb_build_object('nome',k.nome,'finalidade',k.finalidade,'telefone',k.telefone) order by k.nome)
      from genesis_private.campus_canais k where k.campus_id=c.campus_id and k.ativo),'[]'::jsonb))
  from public.campus c where c.codigo=codigo_campus and c.ativo
$$;

-- Contribuições para pessoas com vínculo ativo no campus (atalho do Modo Genesiano): somente ativas e destinadas à divulgação.
create or replace function public.contribuicoes_campus(campus uuid) returns jsonb
language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('finalidade',c.finalidade,'modalidade',c.modalidade,'titular',c.titular,'pix_tipo',c.pix_tipo,
      'pix_chave',c.pix_chave,'banco',c.banco,'agencia',c.agencia,'conta',c.conta,'tipo_conta',c.tipo_conta) order by c.finalidade,c.modalidade),'[]'::jsonb)
  from genesis_private.campus_contribuicoes c
  where c.campus_id=campus and c.ativo and c.divulgar
    and exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=genesis_private.base_pessoa()
      and v.campus_id=campus and v.fim_em is null and v.inicio_em<=statement_timestamp())
$$;

-- O formulário público do Connect lê o Instagram do Cadastro Base (fonte única), com o valor anterior como reserva.
create or replace function public.connect_publico_config(codigo_campus text) returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('nome',c.nome,'idioma',genesis_private.connect_idioma(c.campus_id),
    'ativo',coalesce(p.ativo,false) and a.termo_id is not null,
    'instagram',coalesce((select r.url from genesis_private.campus_redes r where r.campus_id=c.campus_id and r.plataforma='instagram' and r.ativo
      order by r.atualizado_em desc limit 1),p.instagram),
    'aviso',case when a.termo_id is null then null else jsonb_build_object('id',a.termo_id,'versao',a.versao,'conteudo',a.conteudo) end)
  from public.campus c
  left join genesis_private.connect_publico p on p.campus_id=c.campus_id
  left join lateral (select * from genesis_private.connect_aviso(c.campus_id)) a on true
  where c.codigo=codigo_campus and c.ativo
$$;

revoke all on function genesis_private.base_pessoa(),genesis_private.base_funcao(uuid,text),genesis_private.base_comunicacao(uuid),
  genesis_private.base_pode_redes(uuid),genesis_private.base_pode_financeiro(uuid),genesis_private.cadastro_pendencias(uuid) from public,anon,authenticated;
revoke all on function public.cadastro_base_contexto(),public.cadastro_base(uuid),public.cadastro_pendencias_resumo(),
  public.cadastro_dados_salvar(uuid,uuid,integer,jsonb),public.cadastro_rede_salvar(uuid,uuid,uuid,integer,jsonb),
  public.cadastro_canal_salvar(uuid,uuid,uuid,integer,jsonb),public.cadastro_contribuicao_salvar(uuid,uuid,uuid,integer,jsonb),
  public.cadastro_contribuicoes_historico(uuid),public.cadastro_responsavel_definir(uuid,uuid,uuid,text,boolean),
  public.alertas_meus(),public.alerta_marcar_lido(uuid),public.campus_publico(text),public.contribuicoes_campus(uuid),
  public.connect_publico_config(text) from public,anon;
grant execute on function public.cadastro_base_contexto(),public.cadastro_base(uuid),public.cadastro_pendencias_resumo(),
  public.cadastro_dados_salvar(uuid,uuid,integer,jsonb),public.cadastro_rede_salvar(uuid,uuid,uuid,integer,jsonb),
  public.cadastro_canal_salvar(uuid,uuid,uuid,integer,jsonb),public.cadastro_contribuicao_salvar(uuid,uuid,uuid,integer,jsonb),
  public.cadastro_contribuicoes_historico(uuid),public.cadastro_responsavel_definir(uuid,uuid,uuid,text,boolean),
  public.alertas_meus(),public.alerta_marcar_lido(uuid),public.contribuicoes_campus(uuid) to authenticated;
grant execute on function public.campus_publico(text),public.connect_publico_config(text) to anon,authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
select v.codigo,v.processo,v.alteracao,'Adendo 15 · Complemento 01','0.5.8-rc.4','0.5.8-rc.5','A designar',date '2026-12-05'
from (values
  ('cadastro-base','Configuração institucional do campus','Cadastro Base centraliza dados, pastor responsável, Tesouraria, redes, canais e contribuições, com pendências clicáveis.'),
  ('contribuicoes','Formas de contribuição','Cadastro sem 2FA por perfis autorizados, histórico antes/depois e alerta interno a pastor responsável e Tesouraria.')
) v(codigo,processo,alteracao)
where not exists(select 1 from genesis_private.impactos_processos i where i.regra_codigo=v.codigo and i.nova_versao='0.5.8-rc.5');
