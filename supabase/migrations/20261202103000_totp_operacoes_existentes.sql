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
