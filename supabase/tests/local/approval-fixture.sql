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
-- A matriz de autorização e o recibo criptográfico usam definições lidas no Homologa.
-- As tabelas de liderança estão vazias; este cenário é restrito à atribuição administrativa por campus.
create role service_role;
create table genesis_private.atribuicoes_acesso(usuario_id uuid,campus_id uuid,escopo text,papel text,inicio_em timestamptz default now(),revogado_em timestamptz);
create table genesis_private.sessoes_modo_gestao(sessao_id uuid);
alter table genesis_private.vinculos_pessoa_campus add column vinculo_id uuid default gen_random_uuid();
create table genesis_private.liderancas_eixo(pessoa_id uuid,vinculo_local_id uuid,inicio_em timestamptz,fim_em timestamptz);
create table genesis_private.gcs(gc_id uuid,campus_id uuid);
create table genesis_private.gc_liderancas(pessoa_id uuid,gc_id uuid,inicio timestamptz,fim timestamptz);
create table genesis_private.gc_coordenacoes(coordenador uuid,supervisao uuid,campus_id uuid,inicio timestamptz,fim timestamptz);
create table genesis_private.gc_supervisoes(id uuid,pastor uuid,supervisor uuid,campus_id uuid,inicio timestamptz,fim timestamptz);
create table genesis_private.comunicacao_equipe(pessoa_id uuid,campus_id uuid,papel text,inicio timestamptz,fim timestamptz);
create table genesis_private.connect_equipe(pessoa_id uuid,campus_id uuid,inicio_em timestamptz,fim_em timestamptz);
create table genesis_private.ministerio_liderancas(pessoa_id uuid,campus_id uuid,inicio_em timestamptz,fim_em timestamptz);
create table genesis_private.voluntario_designacoes(ocorrencia uuid,pessoa uuid);
create table genesis_private.voluntario_servicos(ocorrencia uuid,publicado boolean,campus_id uuid,dia date);
create table genesis_private.nomeacao_permissoes(pessoa_id uuid,campus_id uuid,inicio_em timestamptz,revogado_em timestamptz);
create table genesis_private.campus_responsaveis(pessoa_id uuid,campus_id uuid,funcao text,inicio_em timestamptz,fim_em timestamptz);
create function genesis_private.gc_genesiano(uuid,uuid) returns boolean language sql as $$ select false $$;
create function genesis_private.secretaria_do_campus(uuid,uuid) returns boolean language sql as $$ select false $$;
create function genesis_private.voluntario_elegivel(uuid,uuid,date) returns boolean language sql as $$ select false $$;

alter table genesis_private.eventos_auditoria rename column ator to ator_usuario_id;
alter table genesis_private.eventos_auditoria rename column op to operacao_id;
alter table genesis_private.eventos_auditoria rename column registro to registro_id;
alter table genesis_private.eventos_auditoria rename column dados to hash_comando;
alter table genesis_private.eventos_auditoria
  alter column hash_comando type bytea using sha256(convert_to(hash_comando::text,'UTF8')),
  add column campus_id uuid,
  add column campus_destino_id uuid,
  add unique(ator_usuario_id,operacao_id,acao);

CREATE OR REPLACE FUNCTION genesis_private.responsavel_valido(pid uuid, cid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select exists(select 1 from genesis_private.cadastro_pessoal d
    join genesis_private.vinculos_pessoa_campus v using(pessoa_id)
    where d.pessoa_id=pid and d.nascimento<=current_date-interval '18 years'
      and v.campus_id=cid and v.fim_em is null and v.inicio_em<=statement_timestamp())
$function$;

CREATE OR REPLACE FUNCTION public.meus_autocadastros(codigo_campus text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(jsonb_agg(to_jsonb(a) order by a.enviado_em desc),'[]'::jsonb)
    from (select s.solicitacao_id,s.estado,s.enviado_em from genesis_private.autocadastros s
      join public.campus c using(campus_id)
      where s.autor_auth_id=auth.uid() and c.codigo=codigo_campus order by s.enviado_em desc limit 20) a
$function$;

CREATE OR REPLACE FUNCTION genesis_private.auditar(acao text, op uuid, dados jsonb, entidade text, registro uuid, origem uuid, destino uuid)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  insert into genesis_private.eventos_auditoria
    (ator_usuario_id,acao,operacao_id,hash_comando,entidade,registro_id,campus_id,campus_destino_id)
  values (genesis_private.ator(),acao,op,sha256(convert_to(dados::text,'UTF8')),entidade,registro,origem,destino)
$function$;

CREATE OR REPLACE FUNCTION genesis_private.iniciar(acao text, op uuid, dados jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare ator_id uuid; anterior genesis_private.eventos_auditoria%rowtype;
begin
  perform pg_advisory_xact_lock(19472026,1);
  ator_id := genesis_private.ator();
  if ator_id is null or op is null then raise exception 'Operação indisponível' using errcode='42501'; end if;
  select * into anterior from genesis_private.eventos_auditoria
    where ator_usuario_id=ator_id and operacao_id=op and eventos_auditoria.acao=iniciar.acao;
  if found then
    if anterior.hash_comando<>sha256(convert_to(dados::text,'UTF8')) then
      raise exception 'Operação reutilizada com parâmetros diferentes' using errcode='22023';
    end if;
    return anterior.registro_id;
  end if;
  return null;
end $function$;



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
     or exists(select 1 from genesis_private.ministerio_liderancas l
       where l.pessoa_id=u.pessoa_id and l.fim_em is null and l.inicio_em<=statement_timestamp()
       and genesis_private.gc_genesiano(u.pessoa_id,l.campus_id))
     or exists(select 1 from genesis_private.voluntario_designacoes a
       join genesis_private.voluntario_servicos v using(ocorrencia)
       where v.publicado and a.pessoa=u.pessoa_id
         and genesis_private.voluntario_elegivel(u.pessoa_id,v.campus_id,v.dia))
     or exists(select 1 from genesis_private.nomeacao_permissoes n join public.campus c using(campus_id)
       where n.pessoa_id=u.pessoa_id and n.revogado_em is null and n.inicio_em<=statement_timestamp() and c.ativo
         and genesis_private.secretaria_do_campus(u.pessoa_id,n.campus_id))
     or exists(select 1 from genesis_private.campus_responsaveis r join public.campus c using(campus_id)
       where r.pessoa_id=u.pessoa_id and r.funcao='pastor_responsavel' and r.fim_em is null
         and r.inicio_em<=statement_timestamp() and c.ativo and genesis_private.gc_genesiano(u.pessoa_id,r.campus_id))
   )
$function$;

CREATE OR REPLACE FUNCTION genesis_private.modo_genesiano_ativo()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select not exists(select 1 from genesis_private.sessoes_modo_gestao m
   where m.sessao_id=genesis_private.sessao_elegivel_para_modo())
$function$;

CREATE OR REPLACE FUNCTION genesis_private.permite(acao text, alvo uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select not genesis_private.modo_genesiano_ativo()
 and exists (select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
   and (s.not_after is null or s.not_after>statement_timestamp()))
 and exists (
 select 1 from genesis_private.atribuicoes_acesso a
 where a.usuario_id=genesis_private.ator() and a.revogado_em is null
 and a.inicio_em <= statement_timestamp()
 and (alvo is null or exists(select 1 from public.campus c where c.campus_id=alvo and c.ativo))
 and ((acao='catalogo' and alvo is null) or a.escopo='global' or (alvo=a.campus_id and exists(select 1 from public.campus c where c.campus_id=a.campus_id and c.ativo)))
 and case acao
 when 'catalogo' then alvo is not null or a.escopo='global' or exists(select 1 from public.campus c where c.campus_id=a.campus_id and c.ativo)
 when 'ler' then a.papel in ('visualizador','operador','admin_campus','united_gestao','united_leitura')
 when 'escrever' then a.papel in ('operador','admin_campus','united_gestao')
 when 'gestao' then a.papel='united_gestao'
 when 'acessos' then a.papel='united_acessos'
 when 'auditar' then a.papel='auditor'
 else false end
 and (acao not in ('gestao','acessos','auditar') or (
 coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false) and exists (
 select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id'
 and s.user_id=auth.uid() and (s.not_after is null or s.not_after>statement_timestamp())
 )))
)
$function$;

CREATE OR REPLACE FUNCTION genesis_private.pessoas_admin(cid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select cid is not null and (genesis_private.permite('gestao',cid) or (
    genesis_private.permite('escrever',cid)
    and coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false)
    and exists (select 1 from auth.sessions s where s.user_id=auth.uid()
      and s.id::text=auth.jwt()->>'session_id' and (s.not_after is null or s.not_after>statement_timestamp()))
    and exists (select 1 from genesis_private.atribuicoes_acesso a where a.usuario_id=genesis_private.ator()
      and a.campus_id=cid and a.escopo='campus' and a.papel='admin_campus'
      and a.inicio_em<=statement_timestamp() and a.revogado_em is null)
  ))
$function$;

CREATE OR REPLACE FUNCTION public.resumo_autocadastros(campus_alvo uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$;

revoke execute on function genesis_private.ator(), genesis_private.curso_pessoa(),
  genesis_private.validar_dados_pessoa(jsonb), genesis_private.responsavel_valido(uuid,uuid),
  genesis_private.auditar(text,uuid,jsonb,text,uuid,uuid,uuid),
  genesis_private.iniciar(text,uuid,jsonb), genesis_private.permite(text,uuid),
  genesis_private.sessao_elegivel_para_modo(), genesis_private.modo_genesiano_ativo(),
  genesis_private.pessoas_admin(uuid)
  from public, anon, authenticated, service_role;
grant execute on function genesis_private.permite(text,uuid) to authenticated;
revoke execute on function public.config_autocadastro(text,text), public.meus_autocadastros(text),
  public.enviar_autocadastro(uuid,text,jsonb,uuid,uuid,text), public.resumo_autocadastros(uuid)
  from public, anon, authenticated, service_role;
grant execute on function public.config_autocadastro(text,text) to anon,authenticated;
grant execute on function public.meus_autocadastros(text), public.enviar_autocadastro(uuid,text,jsonb,uuid,uuid,text),
  public.resumo_autocadastros(uuid) to authenticated;
