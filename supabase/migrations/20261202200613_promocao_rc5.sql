set local lock_timeout = '5s';
-- Original: 20261201080000_resumo_autocadastros.sql
create function public.resumo_autocadastros(campus_alvo uuid) returns jsonb
language plpgsql
stable security definer set search_path = ''
as $$
begin
  if not genesis_private.pessoas_admin(campus_alvo) then
    raise exception 'Operação indisponível' using errcode = '42501';
  end if;
  return (
    select jsonb_build_object(
      'pendentes', count(*) filter (where estado = 'pendente'),
      'aprovados', count(*) filter (where estado = 'aprovado'),
      'recusados', count(*) filter (where estado = 'recusado'),
      'total', count(*)
    )
    from genesis_private.autocadastros
    where campus_id = campus_alvo
  );
end;
$$;

revoke all on function public.resumo_autocadastros(uuid) from public, anon, service_role;
grant execute on function public.resumo_autocadastros(uuid) to authenticated;

-- Original: 20261201080100_codigo_postal_autocadastro.sql
CREATE OR REPLACE FUNCTION public.enviar_autocadastro(op uuid, codigo_campus text, dados jsonb, sistema uuid, genesiano uuid, idioma_escolhido text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare uid uuid:=auth.uid(); cid uuid; pid uuid; nasc date; cfg jsonb; id uuid; email_confirmado text; anterior genesis_private.autocadastros%rowtype;
begin
  if uid is null or op is null or not exists(select 1 from auth.users u where u.id=uid and u.email_confirmed_at is not null) then
    raise exception 'Confirme seu e-mail para enviar' using errcode='42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(uid::text,7301));
  select campus_id into cid from public.campus where codigo=codigo_campus and ativo;
  select * into anterior from genesis_private.autocadastros where autor_auth_id=uid and operacao_id=op;
  if found then
    if anterior.campus_id is distinct from cid or anterior.termo_sistema is distinct from sistema
      or anterior.termo_genesiano is distinct from genesiano
      or (anterior.dados is not null and anterior.dados<>dados) then
      raise exception 'Operação reutilizada com parâmetros diferentes' using errcode='22023';
    end if;
    return anterior.solicitacao_id;
  end if;
  cfg:=public.config_autocadastro(codigo_campus,idioma_escolhido);
  if cid is null or sistema is null or genesiano is not null
    or cfg#>>'{termos,sistema,termo_id}' is distinct from sistema::text then
    raise exception 'Autocadastro indisponível para este campus e idioma' using errcode='22023';
  end if;
  nasc:=genesis_private.validar_dados_pessoa(dados);
  if coalesce(dados->>'pais_residencia','') not in ('BR','AR','PY','OUTRO')
    or nullif(btrim(dados->>'cep'),'') is null
    or (dados->>'pais_residencia'='BR' and btrim(dados->>'cep') !~ '^[0-9]{5}-?[0-9]{3}$') then
    raise exception 'Informe o país e um CEP ou código postal válido' using errcode='22023';
  end if;
  if nasc>current_date-interval '18 years' then
    select pessoa_id into pid from genesis_private.usuarios where usuario_id=genesis_private.ator();
    if not genesis_private.responsavel_valido(pid,cid) then
      raise exception 'O responsável adulto precisa ter cadastro aprovado neste campus' using errcode='22023';
    end if;
  end if;
  select u.email into email_confirmado from auth.users u where u.id=uid;
  if nullif(btrim(dados->>'email_contato'),'') is null then
    raise exception 'Informe um e-mail de contato' using errcode='22023';
  end if;
  if nasc<=current_date-interval '18 years'
    and lower(btrim(dados->>'email_contato')) is distinct from lower(email_confirmado) then
    raise exception 'Use o e-mail confirmado da sua conta' using errcode='22023';
  end if;
  if nullif(btrim(dados->>'escolaridade'),'') is null
    or coalesce(dados->>'como_conheceu','') not in ('Convite de familiar','Convite de amigo','Grupo de Crescimento',
      'Instagram','Outras redes sociais','Evento da Gênesis','Passou em frente à igreja','Indicação de outra igreja','Outro motivo')
    or (dados->>'como_conheceu'='Outro motivo' and nullif(btrim(dados->>'origem_detalhe'),'') is null)
    or coalesce(dados->>'batismo_declarado','') not in ('Sim','Não') then
    raise exception 'Confira escolaridade, como conheceu a Gênesis e batismo' using errcode='22023';
  end if;
  if nullif(btrim(dados->>'whatsapp'),'') is not null
    and length(regexp_replace(dados->>'whatsapp','[^0-9]','','g')) not between 8 and 15 then
    raise exception 'Confira o número de WhatsApp informado' using errcode='22023';
  end if;
  if (select count(*) from genesis_private.autocadastros where autor_auth_id=uid
       and (estado='pendente' or enviado_em>statement_timestamp()-interval '1 day'))>=5 then
    raise exception 'Limite de solicitações atingido. Procure a secretaria do campus.' using errcode='22023';
  end if;
  if exists(select 1 from genesis_private.autocadastros a where a.autor_auth_id=uid and a.estado='pendente'
      and lower(btrim(a.dados->>'nome'))=lower(btrim(enviar_autocadastro.dados->>'nome')) and a.dados->>'nascimento'=enviar_autocadastro.dados->>'nascimento') then
    raise exception 'Já há uma solicitação em análise para esta pessoa' using errcode='23505';
  end if;
  insert into genesis_private.autocadastros(autor_auth_id,campus_id,operacao_id,dados,termo_sistema,termo_genesiano,responsavel_id)
    values(uid,cid,op,dados,sistema,genesiano,pid) returning solicitacao_id into id;
  return id;
end $function$;

-- Original: 20261201080200_situacao_inicial_genesiano.sql
-- Preserva o histórico legado e usa Gênesiano para novos registros.
CREATE OR REPLACE FUNCTION genesis_private.criar_pessoa_ficha(cid uuid, d jsonb, responsavel uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare pid uuid; nasc date; menor boolean;
begin
  perform pg_advisory_xact_lock(19472026,1);
  nasc:=genesis_private.validar_dados_pessoa(d);
  menor:=nasc>current_date-interval '18 years';
  if (menor and not genesis_private.responsavel_valido(responsavel,cid)) or (not menor and responsavel is not null) then
    raise exception 'Confira o responsável legal do campus' using errcode='22023';
  end if;
  if genesis_private.pessoa_candidata(d,nasc) then
    raise exception 'Possível duplicidade. Encaminhe à gestão para conferência.' using errcode='23505';
  end if;
  insert into public.pessoas(nome) values(btrim(d->>'nome')) returning pessoa_id into pid;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pid,cid,statement_timestamp());
  insert into genesis_private.historico_situacao_eclesiastica
    (pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
    values(pid,'genesiano',genesis_private.ator(),cid,1);
  perform genesis_private.salvar_ficha_pessoa(pid,d,nasc,responsavel);
  return pid;
end $function$;

CREATE OR REPLACE FUNCTION public.cadastrar_pessoa(op uuid, nome_pessoa text, campus_alvo uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dados jsonb := jsonb_build_array(btrim(nome_pessoa),campus_alvo);
begin
  id := genesis_private.iniciar('cadastrar',op,dados);
  if campus_alvo is null or not genesis_private.permite('escrever',campus_alvo) then
    raise exception 'Operação indisponível' using errcode='42501';
  end if;
  if id is not null then
    if not genesis_private.ler_pessoa(id) then raise exception 'Operação indisponível' using errcode='42501'; end if;
    return id;
  end if;
  insert into public.pessoas(nome) values (btrim(nome_pessoa)) returning pessoa_id into id;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em)
    values(id,campus_alvo,clock_timestamp());
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
    values(id,'genesiano',genesis_private.ator(),campus_alvo,1);
  perform genesis_private.auditar('cadastrar',op,dados,'pessoa',id,campus_alvo,null);
  return id;
end $function$;

CREATE OR REPLACE FUNCTION public.cadastrar_pessoa_completo(op uuid, campus_alvo uuid, nome_pessoa text, nascimento_pessoa date, email_pessoa text, whatsapp_pessoa text, endereco_pessoa text, profissao_pessoa text, estado_pessoa text, responsavel uuid, confirmacao_admin boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; menor boolean; dados jsonb:=jsonb_build_array(campus_alvo,nome_pessoa,nascimento_pessoa,email_pessoa,whatsapp_pessoa,endereco_pessoa,profissao_pessoa,estado_pessoa,responsavel,confirmacao_admin);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then raise exception 'Operação indisponível' using errcode='42501';end if;
 if confirmacao_admin is distinct from true then raise exception 'Confirme que o cadastro administrativo está autorizado';end if;
 if nascimento_pessoa is null or nascimento_pessoa>current_date or nascimento_pessoa<current_date-interval '130 years' then raise exception 'Data de nascimento inválida';end if;
 if nullif(btrim(email_pessoa),'') is not null and btrim(email_pessoa)!~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' then raise exception 'E-mail de contato inválido';end if;
 menor:=nascimento_pessoa>current_date-interval '18 years';
 if menor and (responsavel is null or not exists(select 1 from genesis_private.cadastro_pessoal d join genesis_private.vinculos_pessoa_campus v on v.pessoa_id=d.pessoa_id where d.pessoa_id=responsavel and d.nascimento<=current_date-interval '18 years' and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())) then raise exception 'Menor exige responsável adulto cadastrado com nascimento e vínculo no campus';end if;
 if not menor and responsavel is not null then raise exception 'Responsável legal nesta etapa somente para menores';end if;
 id:=genesis_private.iniciar('cadastrar_completo',op,dados); if id is not null then return id;end if;
 if exists(select 1 from public.pessoas p join genesis_private.cadastro_pessoal d using(pessoa_id) where lower(btrim(p.nome))=lower(btrim(nome_pessoa)) and d.nascimento=nascimento_pessoa) then raise exception 'Possível duplicidade: mesmo nome e nascimento. Consulte o cadastro existente.' using errcode='23505';end if;
 insert into public.pessoas(nome) values(btrim(nome_pessoa)) returning pessoa_id into id;
 insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(id,campus_alvo,clock_timestamp());
 insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia) values(id,'genesiano',genesis_private.ator(),campus_alvo,1);
 insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,email_contato,whatsapp,endereco,profissao,estado_civil,responsavel_pessoa_id,registrado_por) values(id,nascimento_pessoa,nullif(btrim(email_pessoa),''),nullif(btrim(whatsapp_pessoa),''),nullif(btrim(endereco_pessoa),''),nullif(btrim(profissao_pessoa),''),estado_pessoa,responsavel,genesis_private.ator());
 perform genesis_private.auditar('cadastrar_completo',op,dados,'pessoa',id,campus_alvo,null);return id;
end $function$;

CREATE OR REPLACE FUNCTION public.registrar_situacao(op uuid, alvo uuid, situacao text, versao_esperada integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; seq integer; dados jsonb := jsonb_build_array(alvo,situacao,versao_esperada);
begin
  id := genesis_private.iniciar('situacao',op,dados);
  if not genesis_private.permite('gestao',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if id is not null then return id; end if;
  if situacao = 'frequentador' then
    raise exception 'A situação Frequentador está restrita ao histórico legado' using errcode = '22023';
  end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  select coalesce(max(sequencia),0)+1 into seq from genesis_private.historico_situacao_eclesiastica where pessoa_id=alvo;
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,sequencia)
    values(alvo,situacao,genesis_private.ator(),seq) returning historico_id into id;
  perform genesis_private.auditar('situacao',op,dados,'historico_situacao',id,null,null);
  return id;
end $function$;

-- Original: 20261201080300_base_liderancas_eixos.sql
create table genesis_private.liderancas_eixo (
  lideranca_id uuid primary key default gen_random_uuid(),
  eixo_id uuid not null references public.eixos (eixo_id),
  pessoa_id uuid not null references public.pessoas (pessoa_id),
  vinculo_local_id uuid references genesis_private.vinculos_pessoa_campus (vinculo_id),
  inicio_em timestamptz not null default now(),
  fim_em timestamptz,
  check (fim_em is null or fim_em > inicio_em)
);

create unique index liderancas_eixo_global_aberta
  on genesis_private.liderancas_eixo (eixo_id)
  where vinculo_local_id is null and fim_em is null;

create unique index liderancas_eixo_local_aberta
  on genesis_private.liderancas_eixo (eixo_id, vinculo_local_id, pessoa_id)
  where vinculo_local_id is not null and fim_em is null;

alter table genesis_private.liderancas_eixo enable row level security;
revoke all on genesis_private.liderancas_eixo from public, anon, authenticated, service_role;

create function genesis_private.validar_lideranca_eixo() returns trigger
language plpgsql set search_path = ''
as $$
begin
  if new.vinculo_local_id is not null and not exists (
    select 1
    from genesis_private.vinculos_pessoa_campus v
    join public.campus c using (campus_id)
    join public.eixos e on e.organizacao_id = c.organizacao_id
    where v.vinculo_id = new.vinculo_local_id and v.pessoa_id = new.pessoa_id
      and e.eixo_id = new.eixo_id
  ) then
    raise exception 'Vínculo local incompatível com a liderança' using errcode = '23514';
  end if;
  return new;
end;
$$;

revoke all on function genesis_private.validar_lideranca_eixo() from public, anon, authenticated, service_role;

create trigger validar_lideranca_eixo
  before insert or update on genesis_private.liderancas_eixo
  for each row execute function genesis_private.validar_lideranca_eixo();

create function public.liderancas_eixo(eixo_alvo uuid, campus_alvo uuid) returns jsonb
language plpgsql
stable security definer set search_path = ''
as $$
begin
  if campus_alvo is null then
    if not genesis_private.permite('gestao', null) then
      raise exception 'Operação indisponível' using errcode = '42501';
    end if;
  elsif not genesis_private.permite('ler', campus_alvo) then
    raise exception 'Operação indisponível' using errcode = '42501';
  end if;

  return coalesce((
    select jsonb_agg(
      jsonb_build_object('nome', p.nome, 'campus', c.nome, 'global', l.vinculo_local_id is null)
      order by c.nome nulls first, p.nome
    )
    from genesis_private.liderancas_eixo l
    join public.eixos e on e.eixo_id = l.eixo_id
    join public.pessoas p on p.pessoa_id = l.pessoa_id
    left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
      and v.pessoa_id = l.pessoa_id and v.inicio_em <= statement_timestamp()
      and (v.fim_em is null or v.fim_em > statement_timestamp())
    left join public.campus c on c.campus_id = v.campus_id and c.organizacao_id = e.organizacao_id
    where e.eixo_id = eixo_alvo and l.inicio_em <= statement_timestamp()
      and (l.fim_em is null or l.fim_em > statement_timestamp())
      and genesis_private.ler_pessoa(p.pessoa_id)
      and (
        l.vinculo_local_id is null
        or (c.campus_id is not null and (campus_alvo is null or campus_alvo = c.campus_id)
            and genesis_private.permite('ler', c.campus_id))
      )
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.liderancas_eixo(uuid, uuid) from public, anon, service_role;
grant execute on function public.liderancas_eixo(uuid, uuid) to authenticated;

-- Original: 20261202103000_totp_operacoes_existentes.sql
-- Adendo de 02/12/2026, seções 11 e 12. Aplicar primeiro em homologação.
create table genesis_private.sessoes_reforcadas (
  sessao_id uuid primary key references auth.sessions(id) on delete cascade,
  verificada_em timestamptz not null,
  atividade_em timestamptz not null,
  check (atividade_em >= verificada_em)
);
alter table genesis_private.sessoes_reforcadas enable row level security;
revoke all on table genesis_private.sessoes_reforcadas from public, anon, authenticated, service_role;

create function genesis_private.exigir_totp_recente() returns void
language plpgsql security definer set search_path = ''
as $$
declare
  sessao uuid;
  agora timestamptz := statement_timestamp();
  verificada timestamptz;
begin
  if auth.jwt()->>'aal' = 'aal2' then
    select s.id into sessao
    from auth.sessions s
    where s.id::text = auth.jwt()->>'session_id' and s.user_id = auth.uid()
      and (s.not_after is null or s.not_after > agora);

    select to_timestamp(max((metodo->>'timestamp')::bigint)) into verificada
    from jsonb_array_elements(coalesce(auth.jwt()->'amr', '[]'::jsonb)) metodo
    where metodo->>'method' = 'totp' and metodo->>'timestamp' ~ '^[0-9]{1,12}$';
  end if;

  if sessao is not null and verificada <= agora
    and verificada > agora - interval '4 hours' then
    insert into genesis_private.sessoes_reforcadas as atual (sessao_id, verificada_em, atividade_em)
    select sessao, verificada, agora
    where verificada > agora - interval '30 minutes'
      or exists (select 1 from genesis_private.sessoes_reforcadas r where r.sessao_id = sessao)
    on conflict (sessao_id) do update
      set verificada_em = excluded.verificada_em,
          atividade_em = greatest(atual.atividade_em, excluded.atividade_em)
      where (excluded.verificada_em > atual.verificada_em
               and excluded.verificada_em > agora - interval '30 minutes')
         or (excluded.verificada_em = atual.verificada_em
               and atual.atividade_em > agora - interval '30 minutes');

    if found then return; end if;
  end if;

  raise exception 'Confirme o código do autenticador para continuar'
    using errcode = '42501', detail = 'GENESIS_TOTP_REQUIRED';
end;
$$;
revoke all on function genesis_private.exigir_totp_recente() from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.revisar_autocadastro(op uuid, solicitacao uuid, campus_alvo uuid, aprovar boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a genesis_private.autocadastros%rowtype; pid uuid; resposta uuid;
  cmd jsonb:=jsonb_build_array(solicitacao,campus_alvo,aprovar);
begin
  if not genesis_private.pessoas_admin(campus_alvo) or aprovar is null then raise exception 'Operação indisponível' using errcode='42501';end if;
  if aprovar then
    perform genesis_private.exigir_totp_recente();
  end if;
  resposta:=genesis_private.iniciar('revisar_autocadastro',op,cmd);
  if resposta is not null then return resposta;end if;
  select * into a from genesis_private.autocadastros where solicitacao_id=solicitacao and campus_id=campus_alvo for update;
  if not found or a.estado<>'pendente' then raise exception 'Solicitação indisponível' using errcode='22023';end if;
  if aprovar then
    if a.autor_auth_id is null then raise exception 'Conta do solicitante indisponível' using errcode='22023';end if;
    if a.responsavel_id is null and exists(select 1 from genesis_private.usuarios where auth_user_id=a.autor_auth_id) then
      raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';
    end if;
    pid:=genesis_private.criar_pessoa_ficha(campus_alvo,a.dados,a.responsavel_id);
    if a.responsavel_id is null then
      insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a.autor_auth_id,pid,true);
    end if;
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,
        forma,aceito_em,registrado_em,registrado_por_usuario_id)
      select pid,t,coalesce(a.responsavel_id,pid),case when a.responsavel_id is null then 'propria_pessoa' else 'responsavel_legal' end,
        'digital',a.enviado_em,clock_timestamp(),genesis_private.ator() from unnest(array[a.termo_sistema,a.termo_genesiano]) t where t is not null;
  end if;
  update genesis_private.autocadastros set estado=case when aprovar then 'aprovado' else 'recusado' end,
    dados=null,pessoa_id=pid,revisado_em=statement_timestamp() where solicitacao_id=solicitacao;
  perform genesis_private.auditar('revisar_autocadastro',op,cmd,'autocadastro',solicitacao,campus_alvo,null);
  return solicitacao;
end $function$;

CREATE OR REPLACE FUNCTION public.transferir_vinculo(op uuid, alvo uuid, origem uuid, destino uuid, versao_esperada integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; anterior uuid; instante timestamptz; dados jsonb := jsonb_build_array(alvo,origem,destino,versao_esperada);
begin
  id := genesis_private.iniciar('transferir',op,dados);
  if origem is null or destino is null or origem=destino or not genesis_private.permite('gestao',origem)
     or not genesis_private.permite('gestao',destino) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  perform genesis_private.exigir_totp_recente();
  if id is not null then return id; end if;
  if exists(select 1 from genesis_private.vinculos_pessoa_campus where pessoa_id=alvo and campus_id=destino and fim_em is null) then
    raise exception 'Destino já possui vínculo vigente' using errcode='23505';
  end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  instante := clock_timestamp();
  update genesis_private.vinculos_pessoa_campus set fim_em=instante,
    encerrado_por_usuario_id=genesis_private.ator(),motivo_encerramento='transferencia'
    where pessoa_id=alvo and campus_id=origem and fim_em is null and inicio_em<instante
    returning vinculo_id into anterior;
  if not found then raise exception 'Origem sem vínculo vigente' using errcode='22023'; end if;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em,origem_vinculo_id,autorizacao_simultanea)
    select alvo,destino,instante,anterior,autorizacao_simultanea
    from genesis_private.vinculos_pessoa_campus where vinculo_id=anterior returning vinculo_id into id;
  perform genesis_private.auditar('transferir',op,dados,'vinculo',id,origem,destino);
  return id;
end $function$;

CREATE OR REPLACE FUNCTION public.registrar_situacao(op uuid, alvo uuid, situacao text, versao_esperada integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; seq integer; dados jsonb := jsonb_build_array(alvo,situacao,versao_esperada);
begin
  id := genesis_private.iniciar('situacao',op,dados);
  if not genesis_private.permite('gestao',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  perform genesis_private.exigir_totp_recente();
  if id is not null then return id; end if;
  if situacao = 'frequentador' then
    raise exception 'A situação Frequentador está restrita ao histórico legado' using errcode = '22023';
  end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  select coalesce(max(sequencia),0)+1 into seq from genesis_private.historico_situacao_eclesiastica where pessoa_id=alvo;
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,sequencia)
    values(alvo,situacao,genesis_private.ator(),seq) returning historico_id into id;
  perform genesis_private.auditar('situacao',op,dados,'historico_situacao',id,null,null);
  return id;
end $function$;

CREATE OR REPLACE FUNCTION public.conceder_acesso(op uuid, usuario_alvo uuid, campus_alvo uuid, novo_papel text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dados jsonb := jsonb_build_array(usuario_alvo,campus_alvo,novo_papel);
begin
  id := genesis_private.iniciar('conceder',op,dados);
  -- Papéis globais usam processo administrativo nominal fora desta RPC.
  if campus_alvo is null or usuario_alvo=genesis_private.ator()
     or not genesis_private.permite('acessos',campus_alvo) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  perform genesis_private.exigir_totp_recente();
  if id is not null then return id; end if;
  insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
    values(usuario_alvo,campus_alvo,'campus',novo_papel,genesis_private.ator()) returning atribuicao_id into id;
  perform genesis_private.auditar('conceder',op,dados,'atribuicao',id,campus_alvo,null);
  return id;
end $function$;

CREATE OR REPLACE FUNCTION public.revogar_acesso(op uuid, alvo uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; campus_alvo uuid; dados jsonb := jsonb_build_array(alvo);
begin
  id := genesis_private.iniciar('revogar',op,dados);
  if not genesis_private.permite('acessos',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  perform genesis_private.exigir_totp_recente();
  if id is not null then return id; end if;
  update genesis_private.atribuicoes_acesso set revogado_em=clock_timestamp(),revogado_por_usuario_id=genesis_private.ator()
    where atribuicao_id=alvo and revogado_em is null returning campus_id into campus_alvo;
  if not found then raise exception 'Atribuição indisponível' using errcode='22023'; end if;
  perform genesis_private.auditar('revogar',op,dados,'atribuicao',alvo,campus_alvo,null);
  return alvo;
end $function$;

CREATE OR REPLACE FUNCTION public.consultar_auditoria(campus_alvo uuid DEFAULT NULL::uuid)
 RETURNS TABLE(evento_id uuid, acao text, ocorrido_em timestamp with time zone, resultado text)
 LANGUAGE plpgsql SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not genesis_private.permite('auditar',campus_alvo) then
    raise exception 'Operação indisponível' using errcode='42501';
  end if;
  perform genesis_private.exigir_totp_recente();
  return query select e.evento_id,e.acao,e.ocorrido_em,e.resultado from genesis_private.eventos_auditoria e
  where genesis_private.permite('auditar',campus_alvo)
    and (campus_alvo is null or e.campus_id=campus_alvo or e.campus_destino_id=campus_alvo)
  order by e.ocorrido_em desc,e.evento_id limit 100;
end
$function$;

-- Original: 20261202103100_idade_servico_ministerial.sql
-- Adendo de 02/12/2026, seção 19. As idades dizem respeito à atuação nas equipes.
alter table public.componentes_institucionais
  add column idade_minima_servico smallint
  check (idade_minima_servico between 0 and 120);

update public.componentes_institucionais c
set idade_minima_servico = regra.idade
from (values
  ('worship', 12), ('intercessao', 12), ('arte', 10),
  ('voluntarios', 12), ('midia', 12), ('gourmet', 14), ('store', 16),
  ('connect', 14), ('trilha', 18), ('batismo', 18), ('gc', 18),
  ('one', 18), ('homens', 18), ('mulheres', 18), ('kids', 14), ('teens', 16), ('burning', 16),
  ('lucas', 18), ('amor', 14), ('fe', 14), ('escola', 16),
  ('zeladoria', 16), ('secretaria', 18), ('tesouraria', 18)
) as regra(codigo, idade)
join public.eixos e on true
join public.organizacoes o on o.organizacao_id = e.organizacao_id and o.codigo = 'united'
where c.eixo_id = e.eixo_id and c.codigo = regra.codigo;

-- Original: 20261202103200_impactos_processos.sql
-- Adendo de 02/12/2026, seção 29. Cada impacto é vinculado a uma versão da regra.
create table genesis_private.impactos_processos (
  impacto_id uuid primary key default gen_random_uuid(),
  regra_codigo text not null,
  processo text not null,
  alteracao text not null,
  documento text not null,
  versao_anterior text not null,
  nova_versao text not null,
  responsavel_revisao text not null,
  data_alteracao date not null,
  situacao text not null default 'necessita_revisao'
    check (situacao in ('atualizado','necessita_revisao','em_revisao','atualizado_apos_alteracao')),
  revisado_em timestamptz,
  evidencia_revisao text,
  unique (regra_codigo, processo, nova_versao),
  check (
    (situacao in ('atualizado','atualizado_apos_alteracao')) =
    (revisado_em is not null and nullif(btrim(evidencia_revisao),'') is not null)
  )
);
alter table genesis_private.impactos_processos enable row level security;
revoke all on table genesis_private.impactos_processos from public, anon, authenticated, service_role;

insert into genesis_private.impactos_processos (
  regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao,
  responsavel_revisao, data_alteracao
) values
  ('PESSOAS-TOTP','Acolhimento e Cadastro Único','A aprovação de autocadastros passou a exigir segundo fator.',
   'Fluxo de Acolhimento e Integração','0.5.0-rc.1','0.5.0-rc.2','A designar',date '2026-12-02'),
  ('ACESSOS-TOTP','Administração de acessos','Concessão, revogação e consulta de auditoria passaram a exigir segundo fator.',
   'Procedimento de gestão de acessos','0.5.0-rc.1','0.5.0-rc.2','A designar',date '2026-12-02'),
  ('PESSOAS-VINCULO-TOTP','Vida eclesiástica','Transferência entre campus e alteração de situação de terceiros passaram a exigir segundo fator.',
   'Procedimento de movimentação de Genesianos','0.5.0-rc.1','0.5.0-rc.2','A designar',date '2026-12-02'),
  ('MINISTERIOS-IDADES','Serviço ministerial','O catálogo passou a exibir as idades mínimas aprovadas para servir.',
   'O Serviço em Gênesis','0.5.0-rc.1','0.5.0-rc.2','A designar',date '2026-12-02');

create function public.impactos_processos() returns jsonb
language sql stable security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(to_jsonb(i) order by i.data_alteracao desc, i.processo), '[]'::jsonb)
  from (
    select regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao,
      responsavel_revisao, data_alteracao, situacao, revisado_em
    from genesis_private.impactos_processos
    where genesis_private.permite('gestao',null)
    order by data_alteracao desc, processo
    limit 100
  ) i
$$;
revoke all on function public.impactos_processos() from public, anon, authenticated, service_role;
grant execute on function public.impactos_processos() to authenticated;

-- Original: 20261202173241_revisao_processos.sql
alter table genesis_private.impactos_processos
  add column versao_revisao integer not null default 1,
  add column revisado_por_usuario_id uuid references genesis_private.usuarios(usuario_id);

create function public.registrar_revisao_processo(
  op uuid, alvo uuid, versao_esperada integer, responsavel text, concluida boolean, evidencia text
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  responsavel_limpo text := nullif(btrim(responsavel), '');
  evidencia_limpa text := nullif(btrim(evidencia), '');
  comando jsonb;
  registro uuid;
begin
  if not genesis_private.permite('gestao', null) then
    raise exception 'Operação indisponível' using errcode = '42501';
  end if;
  if responsavel_limpo is null or char_length(responsavel_limpo) > 150
    or lower(responsavel_limpo) = 'a designar' or concluida is null
    or (concluida and evidencia_limpa is null)
    or (not concluida and evidencia_limpa is not null)
    or char_length(evidencia_limpa) > 2000 then
    raise exception 'Confira o responsável e a evidência da revisão' using errcode = '22023';
  end if;

  comando := jsonb_build_array(alvo, versao_esperada, responsavel_limpo, concluida, evidencia_limpa);
  registro := genesis_private.iniciar('registrar_revisao_processo', op, comando);
  if registro is not null then return registro; end if;

  update genesis_private.impactos_processos i
  set responsavel_revisao = responsavel_limpo,
      situacao = case when concluida then 'atualizado_apos_alteracao' else 'em_revisao' end,
      versao_revisao = i.versao_revisao + 1,
      revisado_em = case when concluida then statement_timestamp() end,
      evidencia_revisao = evidencia_limpa,
      revisado_por_usuario_id = case when concluida then genesis_private.ator() end
  where i.impacto_id = alvo and i.versao_revisao = versao_esperada
    and i.situacao in ('necessita_revisao', 'em_revisao')
  returning i.impacto_id into registro;

  if not found then
    raise exception 'A revisão mudou ou foi concluída. Recarregue a lista.' using errcode = '40001';
  end if;
  perform genesis_private.auditar('registrar_revisao_processo', op, comando, 'impacto_processo', registro, null, null);
  return registro;
end;
$$;
revoke all on function public.registrar_revisao_processo(uuid, uuid, integer, text, boolean, text)
  from public, anon, authenticated, service_role;
grant execute on function public.registrar_revisao_processo(uuid, uuid, integer, text, boolean, text)
  to authenticated;

create or replace function public.impactos_processos() returns jsonb
language sql stable security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(to_jsonb(i) order by
    (i.situacao not in ('necessita_revisao', 'em_revisao')), i.data_alteracao desc, i.processo, i.impacto_id), '[]'::jsonb)
  from (
    select impacto_id, regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao,
      responsavel_revisao, data_alteracao, situacao, revisado_em, evidencia_revisao, versao_revisao
    from genesis_private.impactos_processos
    where genesis_private.permite('gestao', null)
  ) i
$$;

-- Original: 20261202174148_alerta_autenticador_reserva.sql
insert into genesis_private.impactos_processos (
  regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao,
  responsavel_revisao, data_alteracao
) values (
  'AUTH-TOTP-RESERVA', 'Segurança da conta',
  'A área pessoal passou a permitir a configuração de um autenticador de reserva.',
  'Procedimento de configuração e recuperação do segundo fator',
  '0.5.0-rc.3', '0.5.0-rc.4', 'A designar', date '2026-12-02'
);

-- Original: 20261202194545_mapa_institucional_e_jornada.sql
create function genesis_private.pode_consultar_mapa(campus_alvo uuid) returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.campus c
    where c.campus_id = campus_alvo and c.ativo and (
      genesis_private.permite('ler', c.campus_id) or exists (
        select 1 from genesis_private.usuarios u
        join genesis_private.vinculos_pessoa_campus v using (pessoa_id)
        join lateral (
          select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h where h.pessoa_id = u.pessoa_id
          order by h.sequencia desc limit 1
        ) situacao on situacao.situacao_codigo in ('genesiano','genesiano_membro')
        where u.usuario_id = genesis_private.ator() and v.campus_id = c.campus_id
          and v.inicio_em <= statement_timestamp()
          and (v.fim_em is null or v.fim_em > statement_timestamp())
      )
    )
  )
$$;

create function public.campus_mapa_institucional() returns jsonb
language sql stable security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'campus_id', c.campus_id, 'nome', c.nome
  ) order by c.nome), '[]'::jsonb)
  from public.campus c where genesis_private.pode_consultar_mapa(c.campus_id)
$$;

create table genesis_private.processos_institucionais (
  processo_id uuid primary key default gen_random_uuid(),
  codigo text not null unique check (codigo ~ '^[a-z0-9][a-z0-9-]*$'),
  nome text not null,
  organizacao_id uuid not null references public.organizacoes(organizacao_id),
  eixo_id uuid references public.eixos(eixo_id),
  classificacao text not null default 'gestao_united' check (classificacao in ('genesianos','gestao_united')),
  responsavel_usuario_id uuid references genesis_private.usuarios(usuario_id)
);

create table genesis_private.versoes_processo (
  processo_id uuid not null references genesis_private.processos_institucionais(processo_id),
  versao integer not null check (versao > 0),
  estado text not null check (estado in ('referencia','minuta','em_aprovacao','publicado')),
  conteudo jsonb not null,
  edicao integer not null default 1,
  autor_usuario_id uuid references genesis_private.usuarios(usuario_id),
  publicado_em timestamptz,
  publicado_por_usuario_id uuid references genesis_private.usuarios(usuario_id),
  primary key (processo_id, versao),
  check ((estado = 'publicado') = (publicado_em is not null and publicado_por_usuario_id is not null))
);
create unique index versoes_processo_aberta on genesis_private.versoes_processo(processo_id)
  where estado in ('minuta','em_aprovacao');

alter table genesis_private.processos_institucionais enable row level security;
alter table genesis_private.versoes_processo enable row level security;
revoke all on table genesis_private.processos_institucionais, genesis_private.versoes_processo
  from public, anon, authenticated, service_role;

create function public.mapa_institucional(campus_alvo uuid) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare igreja public.campus%rowtype;
begin
  if not genesis_private.pode_consultar_mapa(campus_alvo) then
    raise exception 'Mapa indisponível para este campus' using errcode = '42501';
  end if;
  select * into strict igreja from public.campus where campus_id = campus_alvo;
  return jsonb_build_object(
    'eixos', coalesce((
      select jsonb_agg(jsonb_build_object(
        'eixo_id', e.eixo_id, 'nome', e.nome,
        'componentes', coalesce((
          select jsonb_agg(jsonb_build_object(
            'componente_id', m.componente_id, 'codigo', m.codigo, 'nome', m.nome,
            'tipo', m.tipo, 'idade_minima_servico', m.idade_minima_servico
          ) order by m.nome)
          from public.componentes_institucionais m where m.eixo_id = e.eixo_id
        ), '[]'::jsonb),
        'liderancas', coalesce((
          select jsonb_agg(jsonb_build_object('nome', p.nome, 'global', l.vinculo_local_id is null) order by p.nome)
          from genesis_private.liderancas_eixo l
          join public.pessoas p on p.pessoa_id = l.pessoa_id
          left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
          where l.eixo_id = e.eixo_id and l.inicio_em <= statement_timestamp()
            and (l.fim_em is null or l.fim_em > statement_timestamp())
            and (
              (v.campus_id = campus_alvo and v.pessoa_id = l.pessoa_id and v.inicio_em <= statement_timestamp()
                and (v.fim_em is null or v.fim_em > statement_timestamp()))
              or (l.vinculo_local_id is null and genesis_private.permite('ler', null))
            )
        ), '[]'::jsonb)
      ) order by e.ordem)
      from public.eixos e where e.organizacao_id = igreja.organizacao_id
    ), '[]'::jsonb),
    'processos', coalesce((
      select jsonb_agg(jsonb_build_object(
        'processo_id', p.processo_id, 'codigo', p.codigo, 'nome', p.nome, 'eixo_id', p.eixo_id,
        'versao', v.versao, 'edicao', v.edicao, 'estado', v.estado, 'conteudo', v.conteudo, 'publicado_em', v.publicado_em,
        'revisao_pendente', exists (
          select 1 from genesis_private.impactos_processos i
          where i.regra_codigo = p.codigo and i.situacao in ('necessita_revisao','em_revisao')
        )
      ) order by p.nome)
      from genesis_private.processos_institucionais p
      join lateral (
        select * from genesis_private.versoes_processo vr where vr.processo_id = p.processo_id
          and vr.estado in ('publicado','referencia') order by vr.versao desc limit 1
      ) v on true
      where p.organizacao_id = igreja.organizacao_id
        and (p.classificacao = 'genesianos' or genesis_private.permite('gestao', null))
    ), '[]'::jsonb),
    'edicao_united', genesis_private.permite('gestao', null)
  );
end;
$$;

revoke all on function genesis_private.pode_consultar_mapa(uuid) from public, anon, authenticated, service_role;
revoke all on function public.campus_mapa_institucional(), public.mapa_institucional(uuid) from public, anon, authenticated, service_role;
grant execute on function public.campus_mapa_institucional(), public.mapa_institucional(uuid) to authenticated;

-- Conteúdo do Adendo 03, §§30–33. A referência de homologação não é uma publicação documental.
with processo as (
  insert into genesis_private.processos_institucionais(codigo,nome,organizacao_id,eixo_id,classificacao)
  select 'jornada-acolhimento','Jornada Oficial de Acolhimento', e.organizacao_id,e.eixo_id,'genesianos'
  from public.eixos e join public.componentes_institucionais m using (eixo_id)
  where m.codigo = 'connect'
  returning processo_id
)
insert into genesis_private.versoes_processo(processo_id,versao,estado,conteudo)
select processo_id,1,'referencia',$jornada$
{
 "descricao":"Orientação institucional sobre os caminhos do acolhimento.",
 "caminhos":[
  {"nome":"Cadastro antes da Trilha","etapas":[
   "Acolhimento","Ciência do Aviso de Privacidade antes da coleta","Novo cadastro","Situação Em aprovação",
   "Participação na Trilha","Assinatura do Termo de Compromisso no último ato das aulas","Aprovação administrativa",
   "Gabinete de Ambientação","Continuidade da jornada"]},
  {"nome":"Trilha antes do cadastro","etapas":[
   "Acolhimento","Ciência do Aviso de Privacidade antes da coleta","Registro simplificado da Trilha","Participação nas aulas",
   "Novo cadastro em tempo hábil para assinatura","Integração do histórico",
   "Assinatura do Termo de Compromisso no último ato das aulas","Aprovação administrativa","Gabinete de Ambientação","Continuidade da jornada"]},
  {"nome":"Menores","etapas":[
   "Aviso de Privacidade","Novo cadastro pelo responsável","Validação da responsabilidade legal",
   "Termo de Compromisso assinado pelo responsável","Autorização facultativa de imagem e voz","Aprovação cadastral",
   "Jornada adequada à idade","Autorização geral de serviço ministerial antes do primeiro vínculo",
   "Autorização complementar para serviço temporário em outro campus, quando aplicável","Transição para a maioridade"]}
 ],
 "orientacoes":[
  "Batismo e GC são elementos transversais. A ausência de GC não impede automaticamente o serviço.",
  "O batismo é requisito para vínculo ministerial formal.",
  "O cadastro de dependente pelo responsável independe de Trilha individual prévia. Aplicam-se os requisitos próprios de serviço ministerial.",
  "Master ou Gestor autorizado pode conceder dispensa da Trilha ou do Gabinete com segundo fator e justificativa. O Termo de Compromisso é obrigatório.",
  "A dispensa do Gabinete vale até realização ou revogação, com lembretes a cada 30 dias. Com o Gabinete pendente, a revogação impede serviço e novas escalas e preserva os vínculos.",
  "Uma etapa dispensada permanece distinta de uma etapa realizada."
 ]
}
$jornada$::jsonb from processo;

create function public.edicao_processo_institucional(alvo uuid) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not genesis_private.permite('gestao', null) then
    raise exception 'Edição institucional indisponível' using errcode = '42501';
  end if;
  return (
    select jsonb_build_object('versao',v.versao,'edicao',v.edicao,'estado',v.estado,'conteudo',v.conteudo,
      'tem_responsavel',p.responsavel_usuario_id is not null)
    from genesis_private.versoes_processo v join genesis_private.processos_institucionais p using (processo_id) where v.processo_id = alvo and v.estado in ('minuta','em_aprovacao')
  );
end;
$$;

create function public.salvar_processo_institucional(
  op uuid, alvo uuid, versao_base integer, edicao_base integer, conteudo_novo jsonb, acao text
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v genesis_private.versoes_processo%rowtype;
  caminho jsonb;
  etapa jsonb;
  comando jsonb := jsonb_build_array(alvo,versao_base,edicao_base,conteudo_novo,acao);
  destino text;
  anterior uuid;
begin
  if not genesis_private.permite('gestao', null) then
    raise exception 'Edição institucional indisponível' using errcode = '42501';
  end if;
  if acao is null or acao not in ('salvar','encaminhar','publicar') then
    raise exception 'Ação editorial inválida' using errcode = '22023';
  end if;
  anterior := genesis_private.iniciar('editar_processo_institucional',op,comando);
  if anterior is not null then return anterior; end if;

  perform 1 from genesis_private.processos_institucionais p where p.processo_id = alvo for update;
  if not found then raise exception 'Processo indisponível' using errcode = '22023'; end if;
  select * into strict v from genesis_private.versoes_processo w where w.processo_id = alvo order by w.versao desc limit 1;
  if v.versao is distinct from versao_base or v.edicao is distinct from edicao_base then
    raise exception 'A versão mudou. Reabra o processo antes de editar.' using errcode = '40001';
  end if;

  if acao = 'salvar' then
    if jsonb_typeof(conteudo_novo) is distinct from 'object' or pg_column_size(conteudo_novo) > 50000 then
      raise exception 'Conteúdo editorial inválido' using errcode = '22023';
    end if;
    if jsonb_typeof(conteudo_novo->'descricao') is distinct from 'string'
      or nullif(btrim(conteudo_novo->>'descricao'),'') is null
      or jsonb_typeof(conteudo_novo->'caminhos') is distinct from 'array'
      or jsonb_typeof(conteudo_novo->'orientacoes') is distinct from 'array'
      or (conteudo_novo - array['descricao','caminhos','orientacoes']) <> '{}'::jsonb then
      raise exception 'Informe descrição, caminhos e orientações' using errcode = '22023';
    end if;
    if jsonb_array_length(conteudo_novo->'caminhos') not between 1 and 12
      or jsonb_array_length(conteudo_novo->'orientacoes') > 30 then
      raise exception 'Quantidade de caminhos ou orientações inválida' using errcode = '22023';
    end if;
    for caminho in select value from jsonb_array_elements(conteudo_novo->'caminhos') loop
      if jsonb_typeof(caminho) is distinct from 'object'
        or jsonb_typeof(caminho->'nome') is distinct from 'string'
        or nullif(btrim(caminho->>'nome'),'') is null
        or jsonb_typeof(caminho->'etapas') is distinct from 'array'
        or (caminho - array['nome','etapas']) <> '{}'::jsonb then
        raise exception 'Cada caminho precisa de nome e etapas' using errcode = '22023';
      end if;
      if jsonb_array_length(caminho->'etapas') not between 1 and 40 then
        raise exception 'Cada caminho precisa ter entre uma e 40 etapas' using errcode = '22023';
      end if;
      for etapa in select value from jsonb_array_elements(caminho->'etapas') loop
        if jsonb_typeof(etapa) is distinct from 'string' or nullif(btrim(etapa #>> '{}'),'') is null then
          raise exception 'Preencha todas as etapas' using errcode = '22023';
        end if;
      end loop;
    end loop;
    if exists (select 1 from jsonb_array_elements(conteudo_novo->'orientacoes') o(value)
      where jsonb_typeof(o.value) is distinct from 'string' or nullif(btrim(o.value #>> '{}'),'') is null) then
      raise exception 'Preencha todas as orientações' using errcode = '22023';
    end if;

    if v.estado in ('referencia','publicado') then
      insert into genesis_private.versoes_processo(processo_id,versao,estado,conteudo,autor_usuario_id)
        values(alvo,v.versao+1,'minuta',conteudo_novo,genesis_private.ator());
    else
      update genesis_private.versoes_processo w set
        conteudo=conteudo_novo, estado='minuta', edicao=w.edicao+1, autor_usuario_id=genesis_private.ator()
      where w.processo_id=alvo and w.versao=v.versao;
    end if;
  else
    if conteudo_novo is not null or (acao='encaminhar' and v.estado<>'minuta')
      or (acao='publicar' and v.estado<>'em_aprovacao') then
      raise exception 'Transição editorial indisponível' using errcode = '22023';
    end if;
    destino := case when acao='publicar' then 'publicado' else 'em_aprovacao' end;
    if destino='publicado' then
      update genesis_private.processos_institucionais p set responsavel_usuario_id=genesis_private.ator()
      where p.processo_id=alvo and p.responsavel_usuario_id is null;
    end if;
    update genesis_private.versoes_processo w set
      estado=destino, edicao=w.edicao+1,
      publicado_em=case when destino='publicado' then statement_timestamp() end,
      publicado_por_usuario_id=case when destino='publicado' then genesis_private.ator() end
    where w.processo_id=alvo and w.versao=v.versao;
  end if;
  perform genesis_private.auditar('editar_processo_institucional',op,comando,'processo_institucional',alvo,null,null);
  return alvo;
end;
$$;

revoke all on function public.edicao_processo_institucional(uuid),
  public.salvar_processo_institucional(uuid,uuid,integer,integer,jsonb,text) from public, anon, authenticated, service_role;
grant execute on function public.edicao_processo_institucional(uuid),
  public.salvar_processo_institucional(uuid,uuid,integer,integer,jsonb,text) to authenticated;

-- Original: 20261202194659_alerta_jornada_mapa_institucional.sql
insert into genesis_private.impactos_processos (
  regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao,
  responsavel_revisao, data_alteracao
) values (
  'jornada-acolhimento', 'Jornada Oficial de Acolhimento',
  'A jornada passou a estar disponível no Mapa Institucional. Verificar a referência e os documentos vinculados antes da publicação institucional.',
  'Fluxograma da Jornada Oficial de Acolhimento', '0.5.0-rc.4', '0.5.0-rc.5', 'A designar', date '2026-12-02'
) on conflict (regra_codigo, processo, nova_versao) do nothing;

do $checar_promocao$
begin
  if exists(select 1 from public.campus c where c.ativo
    and public.config_autocadastro(c.codigo,'pt') #>> '{termos,sistema,termo_id}' is not null) then
    raise exception 'A promoção requer preservar o bloqueio do autocadastro público';
  end if;
  if has_function_privilege('anon','public.mapa_institucional(uuid)','execute') then
    raise exception 'A consulta do mapa deve exigir autenticação';
  end if;
end;
$checar_promocao$;
