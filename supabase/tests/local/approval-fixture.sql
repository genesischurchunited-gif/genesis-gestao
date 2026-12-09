alter table genesis_private.usuarios alter column usuario_id set default gen_random_uuid();
alter table genesis_private.usuarios add unique(auth_user_id);
alter table genesis_private.autocadastros add column pessoa_id uuid, add column revisado_em timestamptz;
alter table genesis_private.cadastro_pessoal
  add column responsavel_pessoa_id uuid, add column registrado_por uuid,
  add column apelido text, add column sexo text, add column naturalidade text, add column estado_civil text,
  add column escolaridade text, add column email_contato text, add column whatsapp text, add column instagram text,
  add column pais_residencia text, add column cep text, add column logradouro text, add column numero text,
  add column complemento text, add column bairro text, add column cidade text, add column estado text,
  add column profissao text, add column endereco text;
create table public.pessoas(pessoa_id uuid primary key default gen_random_uuid(),nome text not null);
create table genesis_private.vinculos_pessoa_campus(pessoa_id uuid,campus_id uuid,inicio_em timestamptz,fim_em timestamptz);
create table genesis_private.historico_situacao_eclesiastica(pessoa_id uuid,situacao_codigo text,registrada_por_usuario_id uuid,campus_contexto_id uuid,sequencia int);
create table genesis_private.aceites_lgpd(pessoa_id uuid,termo_id uuid not null,aceito_por_pessoa_id uuid,qualidade_aceitante text,forma text,aceito_em timestamptz,registrado_em timestamptz,registrado_por_usuario_id uuid);
create table genesis_private.perfis_secretaria(usuario_id uuid,campus_id uuid);
create function genesis_private.pessoas_admin(cid uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select exists(select from genesis_private.perfis_secretaria where usuario_id=genesis_private.ator() and campus_id=cid)
$$;
create function genesis_private.iniciar(acao text,op uuid,dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare anterior genesis_private.eventos_auditoria%rowtype;
begin
  perform pg_advisory_xact_lock(19472026,1);
  if genesis_private.ator() is null or op is null then raise exception 'Operação indisponível' using errcode='42501'; end if;
  select * into anterior from genesis_private.eventos_auditoria e
  where e.ator=genesis_private.ator() and e.op=iniciar.op and e.acao=iniciar.acao;
  if found and anterior.dados is distinct from dados then raise exception 'Operação reutilizada com parâmetros diferentes' using errcode='22023'; end if;
  return anterior.registro;
end $$;
create function public.resumo_autocadastros(campus_alvo uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
begin
  if not genesis_private.pessoas_admin(campus_alvo) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  return (select jsonb_build_object('total',count(*),'pendentes',count(*) filter(where estado='pendente'),
    'aprovados',count(*) filter(where estado='aprovado'),'recusados',count(*) filter(where estado='recusado'))
    from genesis_private.autocadastros where campus_id=campus_alvo);
end $$;
