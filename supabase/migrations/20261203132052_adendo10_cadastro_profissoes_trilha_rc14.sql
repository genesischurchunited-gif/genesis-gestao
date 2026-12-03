CREATE OR REPLACE FUNCTION public.enviar_autocadastro(op uuid, codigo_campus text, dados jsonb, sistema uuid, genesiano uuid, idioma_escolhido text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare uid uuid:=auth.uid(); cid uuid; pid uuid; nasc date; cfg jsonb; id uuid; email_confirmado text; anterior genesis_private.autocadastros%rowtype;
begin
  dados:=dados-'trilha';
  if uid is null or op is null or not exists(select 1 from auth.users u where u.id=uid and u.email_confirmed_at is not null) then
    raise exception 'Confirme seu e-mail para enviar' using errcode='42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(uid::text,7301));
  select campus_id into cid from public.campus where codigo=codigo_campus and ativo;
  select * into anterior from genesis_private.autocadastros where autor_auth_id=uid and operacao_id=op;
  if found then
    if anterior.campus_id is distinct from cid or anterior.termo_sistema is distinct from sistema
      or anterior.termo_genesiano is distinct from genesiano
      or (anterior.dados is not null and (anterior.dados-'trilha')<>dados) then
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
  resposta:=genesis_private.iniciar('revisar_autocadastro',op,cmd);
  if resposta is not null then return resposta;end if;
  select * into a from genesis_private.autocadastros where solicitacao_id=solicitacao and campus_id=campus_alvo for update;
  if not found or a.estado<>'pendente' then raise exception 'Solicitação indisponível' using errcode='22023';end if;
  if aprovar then
    if a.autor_auth_id is null then raise exception 'Conta do solicitante indisponível' using errcode='22023';end if;
    if a.responsavel_id is null and exists(select 1 from genesis_private.usuarios where auth_user_id=a.autor_auth_id) then
      raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';
    end if;
    pid:=genesis_private.criar_pessoa_ficha(campus_alvo,a.dados-'trilha',a.responsavel_id);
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

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('profissoes-pesquisaveis','Cadastro de Genesianos','Seleção facultativa, pesquisável e múltipla de profissões no cadastro.','Fluxo de cadastro','0.5.0-rc.13','0.5.0-rc.14','A designar',date '2026-12-03'),
 ('trilha-sem-autodeclaracao','Trilha do Genesiano','Autocadastro deixa de recolher e materializar autodeclaração de Trilha.','Fluxo de autocadastro e validação da Trilha','0.5.0-rc.13','0.5.0-rc.14','A designar',date '2026-12-03');
