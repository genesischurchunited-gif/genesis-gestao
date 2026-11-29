alter table genesis_private.termos_lgpd
  add column finalidade text not null default 'sistema' check (finalidade in ('sistema','genesiano'));

alter table genesis_private.cadastro_pessoal
  add column dados_complementares jsonb not null default '{}'::jsonb;

create table genesis_private.autocadastros (
  solicitacao_id uuid primary key default gen_random_uuid(),
  autor_auth_id uuid references auth.users(id) on delete set null,
  campus_id uuid not null references public.campus,
  operacao_id uuid not null,
  dados jsonb,
  termo_sistema uuid not null references genesis_private.termos_lgpd,
  termo_genesiano uuid not null references genesis_private.termos_lgpd,
  responsavel_id uuid references public.pessoas,
  enviado_em timestamptz not null default statement_timestamp(),
  estado text not null default 'pendente' check (estado in ('pendente','aprovado','recusado')),
  pessoa_id uuid references public.pessoas,
  revisado_em timestamptz,
  unique (autor_auth_id, operacao_id)
);
alter table genesis_private.autocadastros enable row level security;
revoke all on genesis_private.autocadastros from public,anon,authenticated;
create index autocadastros_fila on genesis_private.autocadastros(campus_id,enviado_em) where estado='pendente';

create function genesis_private.pessoas_admin(cid uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select cid is not null and (genesis_private.permite('gestao',cid) or (
    genesis_private.permite('escrever',cid)
    and coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false)
    and exists (select 1 from auth.sessions s where s.user_id=auth.uid()
      and s.id::text=auth.jwt()->>'session_id' and (s.not_after is null or s.not_after>statement_timestamp()))
    and exists (select 1 from genesis_private.atribuicoes_acesso a where a.usuario_id=genesis_private.ator()
      and a.campus_id=cid and a.escopo='campus' and a.papel='admin_campus'
      and a.inicio_em<=statement_timestamp() and a.revogado_em is null)
  ))
$$;

create function genesis_private.validar_dados_pessoa(d jsonb) returns date
language plpgsql stable set search_path='' as $$
declare nascimento date; limites constant jsonb := '{
  "nome":160,"nascimento":10,"apelido":80,"sexo":20,"naturalidade":120,
  "estado_civil":20,"tipo_documento":30,"documento":40,"tipo_sanguineo":4,
  "escolaridade":80,"profissao_outra":120,"email_contato":254,"whatsapp":40,"instagram":120,
  "pais_residencia":80,"cep":20,"logradouro":160,"numero":30,"complemento":120,
  "bairro":120,"cidade":120,"estado":120,"familiar":160,"vinculo_familiar":40,
  "batismo_declarado":30,"igreja_batismo":160,"data_batismo":10,
  "aptidoes":500,"interesses":500,"trilha":40
}'; campo text; valor jsonb;
begin
  if jsonb_typeof(d) is distinct from 'object' or octet_length(d::text)>12000 then
    raise exception 'Dados do cadastro inválidos' using errcode='22023';
  end if;
  for campo,valor in select key,value from jsonb_each(d) loop
    if campo='profissoes' then
      if jsonb_typeof(valor)<>'array' then raise exception 'Profissões inválidas' using errcode='22023'; end if;
      if jsonb_array_length(valor)>25 or exists(select 1 from jsonb_array_elements(valor) e
         where jsonb_typeof(e)<>'string' or length(e#>>'{}') not between 1 and 80) then
        raise exception 'Profissões inválidas' using errcode='22023';
      end if;
    elsif not limites ? campo or jsonb_typeof(valor)<>'string' or length(valor#>>'{}')>(limites->>campo)::int then
      raise exception 'Campo de cadastro inválido' using errcode='22023';
    end if;
  end loop;
  if length(btrim(coalesce(d->>'nome',''))) not between 2 and 160 or coalesce(d->>'nascimento','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then
    raise exception 'Informe nome completo e nascimento' using errcode='22023';
  end if;
  nascimento:=(d->>'nascimento')::date;
  if nascimento>current_date or nascimento<current_date-interval '130 years'
    or nullif(d->>'sexo','') not in ('masculino','feminino','nao_informado')
    or nullif(d->>'estado_civil','') not in ('solteiro','casado','divorciado','viuvo','outro','nao_informado')
    or coalesce(d->>'email_contato','') !~ '^([^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+)?$'
    or (d->>'instagram' is not null and d->>'instagram' !~ '^(@?[A-Za-z0-9._]{1,30})?$') then
    raise exception 'Confira nascimento, estado civil e contatos' using errcode='22023';
  end if;
  return nascimento;
end $$;

create function genesis_private.pessoa_candidata(d jsonb, nascimento date, exceto uuid default null) returns boolean
language sql stable set search_path='' as $$
  select exists (select 1 from public.pessoas p join genesis_private.cadastro_pessoal c using(pessoa_id)
    where p.pessoa_id is distinct from exceto and (
      (lower(regexp_replace(btrim(p.nome),'[[:space:]]+',' ','g'))=lower(regexp_replace(btrim(d->>'nome'),'[[:space:]]+',' ','g'))
       and c.nascimento=$2)
      or (length(regexp_replace(coalesce(d->>'documento',''),'[^[:alnum:]]','','g'))>=4
        and lower(c.dados_complementares->>'tipo_documento')=lower(d->>'tipo_documento')
        and lower(regexp_replace(c.dados_complementares->>'documento','[^[:alnum:]]','','g'))=
            lower(regexp_replace(d->>'documento','[^[:alnum:]]','','g')))
    ))
$$;

create function genesis_private.salvar_ficha_pessoa(pid uuid, d jsonb, nascimento date, responsavel uuid) returns void
language sql set search_path='' as $$
  insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,responsavel_pessoa_id,registrado_por,
    apelido,sexo,naturalidade,estado_civil,escolaridade,email_contato,whatsapp,instagram,
    pais_residencia,cep,logradouro,numero,complemento,bairro,cidade,estado,profissao,endereco,dados_complementares)
  values(pid,nascimento,responsavel,genesis_private.ator(),nullif(d->>'apelido',''),nullif(d->>'sexo',''),
    nullif(d->>'naturalidade',''),nullif(d->>'estado_civil',''),nullif(d->>'escolaridade',''),
    nullif(d->>'email_contato',''),nullif(d->>'whatsapp',''),nullif(d->>'instagram',''),
    nullif(d->>'pais_residencia',''),nullif(d->>'cep',''),nullif(d->>'logradouro',''),nullif(d->>'numero',''),
    nullif(d->>'complemento',''),nullif(d->>'bairro',''),nullif(d->>'cidade',''),nullif(d->>'estado',''),
    left(nullif(concat_ws(', ',(select string_agg(x,', ') from jsonb_array_elements_text(d->'profissoes') x),nullif(d->>'profissao_outra','')),''),120),
    left(nullif(concat_ws(', ',nullif(d->>'logradouro',''),nullif(d->>'numero',''),nullif(d->>'bairro',''),nullif(d->>'cidade',''),nullif(d->>'estado','')),''),400),
    d - array['nome','nascimento','apelido','sexo','naturalidade','estado_civil','escolaridade','email_contato',
      'whatsapp','instagram','pais_residencia','cep','logradouro','numero','complemento','bairro','cidade','estado'])
$$;

create function genesis_private.responsavel_valido(pid uuid,cid uuid) returns boolean
language sql stable set search_path='' as $$
  select exists(select 1 from genesis_private.cadastro_pessoal d
    join genesis_private.vinculos_pessoa_campus v using(pessoa_id)
    where d.pessoa_id=pid and d.nascimento<=current_date-interval '18 years'
      and v.campus_id=cid and v.fim_em is null and v.inicio_em<=statement_timestamp())
$$;

create function genesis_private.criar_pessoa_ficha(cid uuid,d jsonb,responsavel uuid) returns uuid
language plpgsql set search_path='' as $$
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
    values(pid,case when menor then 'genesiano' else 'frequentador' end,genesis_private.ator(),cid,1);
  perform genesis_private.salvar_ficha_pessoa(pid,d,nasc,responsavel);
  return pid;
end $$;

create function public.cadastrar_ficha_pessoa(op uuid,campus_alvo uuid,dados jsonb,responsavel uuid) returns uuid
language plpgsql security definer set search_path='' as $$
declare pid uuid; comando jsonb:=jsonb_build_array(campus_alvo,dados,responsavel);
begin
  if not genesis_private.pessoas_admin(campus_alvo) then raise exception 'Operação indisponível' using errcode='42501';end if;
  pid:=genesis_private.iniciar('cadastrar_ficha',op,comando);
  if pid is not null then return pid;end if;
  pid:=genesis_private.criar_pessoa_ficha(campus_alvo,dados,responsavel);
  perform genesis_private.auditar('cadastrar_ficha',op,comando,'pessoa',pid,campus_alvo,null);
  return pid;
end $$;

create function public.ficha_pessoa(alvo uuid,campus_alvo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
  select (to_jsonb(d)-'registrado_por'-'telefone_alternativo'-'dados_complementares') || d.dados_complementares
    from genesis_private.cadastro_pessoal d where d.pessoa_id=alvo and genesis_private.pessoas_admin(campus_alvo)
    and exists (select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=alvo
      and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
$$;

create function public.corrigir_nascimento_pessoa(op uuid,alvo uuid,campus_alvo uuid,
    versao_esperada integer,nascimento_novo date,motivo text) returns uuid
language plpgsql security definer set search_path='' as $$
declare anterior date; d jsonb; nome_atual text;
begin
  if not genesis_private.pessoas_admin(campus_alvo) then raise exception 'Operação indisponível' using errcode='42501';end if;
  if genesis_private.iniciar('corrigir_nascimento',op,jsonb_build_array(alvo,campus_alvo,versao_esperada,nascimento_novo,motivo)) is not null then return alvo; end if;
  d:=public.ficha_pessoa(alvo,campus_alvo);
  if d is null then raise exception 'Operação indisponível' using errcode='42501';end if;
  select p.nome into nome_atual from public.pessoas p where p.pessoa_id=alvo and p.versao=versao_esperada for update;
  if not found then raise exception 'Reabra a ficha para obter a versão atual' using errcode='40001';end if;
  anterior:=(d->>'nascimento')::date;
  if nascimento_novo is null or nascimento_novo>current_date or nascimento_novo<current_date-interval '130 years'
    or coalesce(length(btrim(motivo)),0) not between 5 and 250 then
    raise exception 'Informe a nova data e o motivo da correção' using errcode='22023';
  end if;
  if (anterior>current_date-interval '18 years') is distinct from (nascimento_novo>current_date-interval '18 years') then
    raise exception 'Mudança da faixa de responsabilidade requer conferência da gestão' using errcode='22023';
  end if;
  if genesis_private.pessoa_candidata(d || jsonb_build_object('nome',nome_atual),nascimento_novo,alvo) then
    raise exception 'Possível duplicidade. Confira o cadastro.' using errcode='23505';
  end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo;
  update genesis_private.cadastro_pessoal set nascimento=nascimento_novo,atualizado_em=clock_timestamp() where pessoa_id=alvo;
  perform genesis_private.auditar('corrigir_nascimento',op,jsonb_build_array(alvo,campus_alvo,versao_esperada,nascimento_novo,motivo),'pessoa',alvo,campus_alvo,null);
  return alvo;
end $$;

create function public.config_autocadastro(codigo_campus text,idioma_escolhido text) returns jsonb
language sql stable security definer set search_path='' as $$
  select jsonb_build_object('nome',c.nome,'pais',c.pais,'termos',
    coalesce((select jsonb_object_agg(t.finalidade,to_jsonb(t)-'criado_em'-'publicado_em'-'idioma')
      from (select distinct on (l.finalidade) l.* from genesis_private.termos_lgpd l
        where l.publicado_em<=statement_timestamp() and l.idioma=idioma_escolhido
        order by l.finalidade,l.publicado_em desc,l.termo_id) t),'{}'::jsonb))
  from public.campus c where c.codigo=codigo_campus and c.ativo
$$;

create function public.enviar_autocadastro(op uuid,codigo_campus text,dados jsonb,
    sistema uuid,genesiano uuid,idioma_escolhido text) returns uuid
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); cid uuid; pid uuid; nasc date; cfg jsonb; id uuid; anterior genesis_private.autocadastros%rowtype;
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
  if cid is null or sistema is null or genesiano is null
    or cfg#>>'{termos,sistema,termo_id}' is distinct from sistema::text
    or cfg#>>'{termos,genesiano,termo_id}' is distinct from genesiano::text then
    raise exception 'Autocadastro indisponível para este campus e idioma' using errcode='22023';
  end if;
  nasc:=genesis_private.validar_dados_pessoa(dados);
  if nasc>current_date-interval '18 years' then
    select pessoa_id into pid from genesis_private.usuarios where usuario_id=genesis_private.ator();
    if not genesis_private.responsavel_valido(pid,cid) then
      raise exception 'O responsável adulto precisa ter cadastro aprovado neste campus' using errcode='22023';
    end if;
  elsif coalesce(dados->>'instagram','')='' or length(regexp_replace(coalesce(dados->>'whatsapp',''),'[^0-9]','','g')) not between 8 and 15 then
    raise exception 'Informe WhatsApp e Instagram' using errcode='22023';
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
end $$;

create function public.listar_autocadastros(campus_alvo uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
  if not genesis_private.pessoas_admin(campus_alvo) then raise exception 'Operação indisponível' using errcode='42501';end if;
  return coalesce((select jsonb_agg(to_jsonb(a) order by a.enviado_em) from (
    select solicitacao_id,enviado_em,dados,responsavel_id
    from genesis_private.autocadastros where campus_id=campus_alvo and estado='pendente'
    order by enviado_em,solicitacao_id limit 100) a),'[]'::jsonb);
end $$;

create function public.revisar_autocadastro(op uuid,solicitacao uuid,campus_alvo uuid,aprovar boolean) returns uuid
language plpgsql security definer set search_path='' as $$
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
    pid:=genesis_private.criar_pessoa_ficha(campus_alvo,a.dados,a.responsavel_id);
    if a.responsavel_id is null then
      insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a.autor_auth_id,pid,true);
    end if;
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,
        forma,aceito_em,registrado_em,registrado_por_usuario_id)
      select pid,t,coalesce(a.responsavel_id,pid),case when a.responsavel_id is null then 'propria_pessoa' else 'responsavel_legal' end,
        'digital',a.enviado_em,clock_timestamp(),genesis_private.ator() from unnest(array[a.termo_sistema,a.termo_genesiano]) t;
  end if;
  update genesis_private.autocadastros set estado=case when aprovar then 'aprovado' else 'recusado' end,
    dados=null,pessoa_id=pid,revisado_em=statement_timestamp() where solicitacao_id=solicitacao;
  perform genesis_private.auditar('revisar_autocadastro',op,cmd,'autocadastro',solicitacao,campus_alvo,null);
  return solicitacao;
end $$;

revoke execute on function genesis_private.pessoas_admin(uuid),genesis_private.validar_dados_pessoa(jsonb),
  genesis_private.pessoa_candidata(jsonb,date,uuid),genesis_private.salvar_ficha_pessoa(uuid,jsonb,date,uuid),
  genesis_private.responsavel_valido(uuid,uuid),genesis_private.criar_pessoa_ficha(uuid,jsonb,uuid)
  from public,anon,authenticated;
revoke execute on function public.config_autocadastro(text,text),public.cadastrar_ficha_pessoa(uuid,uuid,jsonb,uuid),
  public.ficha_pessoa(uuid,uuid),public.corrigir_nascimento_pessoa(uuid,uuid,uuid,integer,date,text),
  public.enviar_autocadastro(uuid,text,jsonb,uuid,uuid,text),public.listar_autocadastros(uuid),
  public.revisar_autocadastro(uuid,uuid,uuid,boolean) from public,anon,authenticated;
grant execute on function public.config_autocadastro(text,text) to anon,authenticated;
grant execute on function public.cadastrar_ficha_pessoa(uuid,uuid,jsonb,uuid),public.ficha_pessoa(uuid,uuid),
  public.corrigir_nascimento_pessoa(uuid,uuid,uuid,integer,date,text),public.enviar_autocadastro(uuid,text,jsonb,uuid,uuid,text),
  public.listar_autocadastros(uuid),public.revisar_autocadastro(uuid,uuid,uuid,boolean) to authenticated;

create function public.contexto_ficha_pessoas() returns jsonb
language sql stable security definer set search_path='' as $$
  select jsonb_build_object('admin',coalesce((select jsonb_agg(c.campus_id)
    from public.campus c where genesis_private.pessoas_admin(c.campus_id)),'[]'::jsonb),
    'pessoa', genesis_private.ator() is not null)
$$;
revoke execute on function public.contexto_ficha_pessoas() from public,anon,authenticated;
grant execute on function public.contexto_ficha_pessoas() to authenticated;

create function public.meus_autocadastros(codigo_campus text) returns jsonb
language sql stable security definer set search_path='' as $$
  select coalesce(jsonb_agg(to_jsonb(a) order by a.enviado_em desc),'[]'::jsonb)
    from (select s.solicitacao_id,s.estado,s.enviado_em from genesis_private.autocadastros s
      join public.campus c using(campus_id)
      where s.autor_auth_id=auth.uid() and c.codigo=codigo_campus order by s.enviado_em desc limit 20) a
$$;
revoke execute on function public.meus_autocadastros(text) from public,anon,authenticated;
grant execute on function public.meus_autocadastros(text) to authenticated;
