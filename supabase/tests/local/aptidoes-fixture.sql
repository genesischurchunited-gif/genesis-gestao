-- Fixture mínima; nenhum dado ou endpoint remoto.
create role anon;
create role authenticated;
create schema auth;
create schema genesis_private;
create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz);
create table public.campus(campus_id uuid primary key,codigo text,nome text,pais text,ativo boolean);
create table genesis_private.usuarios(usuario_id uuid primary key,pessoa_id uuid,auth_user_id uuid,ativo boolean);
create table auth.sessions(id uuid primary key,user_id uuid,not_after timestamptz);
create table genesis_private.cadastro_pessoal(pessoa_id uuid primary key,nascimento date,dados_complementares jsonb not null,atualizado_em timestamptz);
create table genesis_private.autocadastros(solicitacao_id uuid primary key default gen_random_uuid(),autor_auth_id uuid,campus_id uuid,operacao_id uuid,dados jsonb,termo_sistema uuid,termo_genesiano uuid,responsavel_id uuid,estado text default 'pendente',enviado_em timestamptz default now());
create table genesis_private.eventos_auditoria(ator uuid,acao text,op uuid,dados jsonb,entidade text,registro uuid);
create table genesis_private.termos_lgpd(termo_id uuid,finalidade text,criado_em timestamptz,pub_dummy boolean,publicado_em timestamptz,idioma text);

create function auth.jwt() returns jsonb language sql stable as $$
  select nullif(current_setting('request.jwt.claims',true),'')::jsonb
$$;
create function auth.uid() returns uuid language sql stable as $$ select (auth.jwt()->>'sub')::uuid $$;
create function genesis_private.ator() returns uuid language sql stable security definer set search_path to '' as $$
  select usuario_id from genesis_private.usuarios where auth_user_id=auth.uid() and ativo
$$;
create function genesis_private.curso_pessoa() returns uuid language sql stable security definer set search_path to '' as $$
  select u.pessoa_id from genesis_private.usuarios u
  join auth.sessions s on s.user_id=auth.uid() and s.id::text=auth.jwt()->>'session_id'
  where u.usuario_id=genesis_private.ator() and u.ativo
    and (s.not_after is null or s.not_after>statement_timestamp())
$$;
create function genesis_private.auditar(acao text, op uuid, dados jsonb, entidade text, registro uuid, origem uuid, destino uuid)
returns void language sql security definer set search_path to '' as $$
  insert into genesis_private.eventos_auditoria values (genesis_private.ator(),acao,op,dados,entidade,registro)
$$;
create function genesis_private.responsavel_valido(uuid,uuid) returns boolean language sql as $$ select false $$;
create function public.config_autocadastro(codigo_campus text, idioma_escolhido text)
returns jsonb language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('nome',c.nome,'pais',c.pais,'termos',
    coalesce((select jsonb_object_agg(t.finalidade,to_jsonb(t)-'criado_em'-'publicado_em'-'idioma')
      from (select distinct on (l.finalidade) l.* from genesis_private.termos_lgpd l
        where l.publicado_em<=statement_timestamp() and l.idioma=idioma_escolhido
        order by l.finalidade,l.publicado_em desc,l.termo_id) t),'{}'::jsonb))
  from public.campus c where c.codigo=codigo_campus and c.ativo
$$;
create function genesis_private.validar_dados_pessoa(d jsonb) returns date language plpgsql stable set search_path to ''
as $$
declare nascimento date; limites constant jsonb := '{
  "nome":160,"nascimento":10,"apelido":80,"sexo":20,"naturalidade":120,
  "estado_civil":20,"tipo_documento":30,"documento":40,"tipo_sanguineo":4,
  "escolaridade":80,"profissao_outra":120,"email_contato":254,"whatsapp":40,"instagram":120,
  "pais_residencia":80,"cep":20,"logradouro":160,"numero":30,"complemento":120,
  "bairro":120,"cidade":120,"estado":120,"familiar":160,"vinculo_familiar":40,
  "como_conheceu":80,"origem_detalhe":160,"batismo_declarado":30,"igreja_batismo":160,"data_batismo":10,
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
end
$$;
create function public.meus_autocadastros(codigo_campus text) returns jsonb language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(a.solicitacao_id),'[]'::jsonb)
    from genesis_private.autocadastros a join public.campus c using (campus_id)
    where a.autor_auth_id=auth.uid() and c.codigo=codigo_campus
$$;
insert into public.campus values (gen_random_uuid(),'bahia','Campus fictício Bahia','BR',true),(gen_random_uuid(),'rio','Campus fictício Rio','BR',true);
insert into genesis_private.termos_lgpd (termo_id,finalidade,publicado_em,idioma) values(gen_random_uuid(),'sistema',now()-interval '1 day','pt');
