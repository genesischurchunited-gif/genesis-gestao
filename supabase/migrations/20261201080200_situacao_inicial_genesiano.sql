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
