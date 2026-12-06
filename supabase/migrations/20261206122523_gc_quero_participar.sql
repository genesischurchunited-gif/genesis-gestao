-- Quero participar v1.0 (DIR-GENESIANO-PARTICIPACAO-GC-MINISTERIO-20261206, 281c36c) · exclusivamente GC.
-- Interesse privado de contato do Genesiano sem vínculo formal ativo, dirigido à liderança vigente do GC.
-- Sem vínculo, presença, visita, fila, prazo, e-mail ou push. Sem histórico/acompanhamento pelo Genesiano.
-- Menores: não há modelo geral de representação legal no Cadastro Único; o servidor recusa o envio por conta de menor
-- e sem data de nascimento e orienta regularização (nenhuma autorização é presumida). Ministérios: nenhuma API de interesse.
create table genesis_private.gc_interesses (
  id uuid primary key default gen_random_uuid(),
  gc_id uuid not null references genesis_private.gcs(gc_id),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  autor_usuario_id uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  estado text not null default 'aberto' check (estado in ('aberto','ciente','encerrado')),
  ciente_em timestamptz, ciente_por uuid references genesis_private.usuarios(usuario_id),
  encerrado_em timestamptz, encerrado_por uuid references genesis_private.usuarios(usuario_id)
);
create unique index gc_interesses_aberto_unico on genesis_private.gc_interesses(pessoa_id,gc_id) where estado<>'encerrado';
alter table genesis_private.gc_interesses enable row level security;
revoke all on genesis_private.gc_interesses from public, anon, authenticated;

-- Liderança habilitada: líder vigente do GC, Genesiano ativo no campus do GC (mesma regra de elegibilidade do modo).
create or replace function genesis_private.gc_lider_habilitado(grupo uuid, pessoa uuid default null)
returns boolean language sql stable security definer set search_path to '' as $$
  select exists(select 1 from genesis_private.gc_liderancas l join genesis_private.gcs g using(gc_id)
    where l.gc_id=grupo and g.ativo and l.fim is null and l.inicio<=statement_timestamp()
      and (pessoa is null or l.pessoa_id=pessoa)
      and genesis_private.gc_genesiano(l.pessoa_id,g.campus_id))
$$;
revoke all on function genesis_private.gc_lider_habilitado(uuid,uuid) from public, anon, authenticated;

-- Diretório: mesmos filtros e privacidade; acrescenta id, perfil e se há liderança habilitada (sem nomes de líderes).
create or replace function public.gc_diretorio(campus_alvo uuid)
returns jsonb language sql stable security definer set search_path to '' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',g.gc_id,'nome',g.nome,'bairro',g.bairro,'endereco',case when g.endereco_autorizado then g.endereco end,
   'dia',g.dia_semana,'horario',g.horario,'perfil',g.perfil,'lider_habilitado',genesis_private.gc_lider_habilitado(g.gc_id)) order by g.nome),'[]'::jsonb)
 from genesis_private.gcs g join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
 where g.campus_id=campus_alvo and g.ativo and genesis_private.gc_genesiano(u.pessoa_id,campus_alvo)
$$;

create or replace function public.gc_interesse_enviar(op uuid, grupo uuid)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu genesis_private.usuarios%rowtype; g genesis_private.gcs%rowtype; nasc date; registro uuid;
  cmd jsonb:=jsonb_build_array(grupo);
begin
  select * into eu from genesis_private.usuarios where usuario_id=genesis_private.ator();
  if eu.usuario_id is null or eu.pessoa_id is null or not exists(select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id'
     and s.user_id=auth.uid() and (s.not_after is null or s.not_after>statement_timestamp())) then
    raise exception 'Seu cadastro ainda não está vinculado a esta conta. Procure a Secretaria do campus.' using errcode='42501';
  end if;
  select * into g from genesis_private.gcs where gc_id=grupo and ativo;
  if g.gc_id is null or not genesis_private.gc_genesiano(eu.pessoa_id,g.campus_id) then
    raise exception 'GC indisponível para o seu cadastro.' using errcode='42501';
  end if;
  registro:=genesis_private.iniciar('gc_interesse_enviar',op,cmd);
  if registro is not null then return jsonb_build_object('recebido',true); end if;
  perform pg_advisory_xact_lock(19472026,hashtext(eu.pessoa_id::text||grupo::text));
  if exists(select 1 from genesis_private.gc_participacoes v join genesis_private.gcs x using(gc_id)
     where v.pessoa_id=eu.pessoa_id and v.principal and v.encerrada_em is null and x.ativo) then
    raise exception 'Você já tem vínculo com um GC. Para conhecer outro, faça uma visita; mudanças seguem a transferência.' using errcode='22023';
  end if;
  if not genesis_private.gc_lider_habilitado(grupo) or genesis_private.gc_lider_habilitado(grupo,eu.pessoa_id) then
    raise exception 'Este GC ainda não tem liderança habilitada para receber interesse.' using errcode='22023';
  end if;
  select c.nascimento into nasc from genesis_private.cadastro_pessoal c where c.pessoa_id=eu.pessoa_id;
  if nasc is null then
    raise exception 'Registre sua data de nascimento com a Secretaria do campus antes de enviar.' using errcode='22023';
  end if;
  if nasc>current_date-interval '18 years' then
    raise exception 'Para menores de 18 anos, o interesse depende de representação legal válida. Procure a Secretaria do campus.' using errcode='22023';
  end if;
  select id into registro from genesis_private.gc_interesses where pessoa_id=eu.pessoa_id and gc_id=grupo and estado<>'encerrado';
  if registro is null then
    insert into genesis_private.gc_interesses(gc_id,campus_id,pessoa_id,autor_usuario_id)
      values(grupo,g.campus_id,eu.pessoa_id,eu.usuario_id) returning id into registro;
  end if;
  perform genesis_private.auditar('gc_interesse_enviar',op,cmd,'gc_interesse',registro,g.campus_id,null);
  return jsonb_build_object('recebido',true);
end $$;

-- Liderança: somente líder vigente e habilitado do GC, no Modo Gestão. Coordenação/supervisão não recebem.
create or replace function public.gc_interesses_recebidos()
returns jsonb language sql stable security definer set search_path to '' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',i.id,'gc',g.nome,'campus_id',g.campus_id,'pessoa',p.nome,
   'criado_em',i.criado_em,'estado',i.estado) order by i.criado_em),'[]'::jsonb)
 from genesis_private.gc_interesses i join genesis_private.gcs g using(gc_id) join public.pessoas p on p.pessoa_id=i.pessoa_id
 join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
 where i.estado<>'encerrado' and not genesis_private.modo_genesiano_ativo()
   and genesis_private.gc_lider_habilitado(i.gc_id,u.pessoa_id)
   and exists(select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
     and (s.not_after is null or s.not_after>statement_timestamp()))
$$;

create or replace function public.gc_interesse_tratar(op uuid, interesse uuid, acao text)
returns void language plpgsql security definer set search_path to '' as $$
declare eu genesis_private.usuarios%rowtype; i genesis_private.gc_interesses%rowtype; registro uuid; cmd jsonb:=jsonb_build_array(interesse,acao);
begin
  select * into eu from genesis_private.usuarios where usuario_id=genesis_private.ator();
  select * into i from genesis_private.gc_interesses where id=interesse for update;
  if eu.usuario_id is null or i.id is null or i.estado='encerrado' or genesis_private.modo_genesiano_ativo()
     or not genesis_private.gc_lider_habilitado(i.gc_id,eu.pessoa_id)
     or not exists(select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
       and (s.not_after is null or s.not_after>statement_timestamp())) then
    raise exception 'Interesse indisponível' using errcode='42501';
  end if;
  if acao not in ('ciente','encerrar') then raise exception 'Ação inválida' using errcode='22023'; end if;
  registro:=genesis_private.iniciar('gc_interesse_tratar',op,cmd);
  if registro is not null then return; end if;
  if acao='ciente' then
    update genesis_private.gc_interesses set estado='ciente',ciente_em=statement_timestamp(),ciente_por=eu.usuario_id where id=interesse and estado='aberto';
  else
    update genesis_private.gc_interesses set estado='encerrado',encerrado_em=statement_timestamp(),encerrado_por=eu.usuario_id where id=interesse;
  end if;
  perform genesis_private.auditar('gc_interesse_tratar',op,cmd,'gc_interesse',interesse,i.campus_id,null);
end $$;

revoke all on function public.gc_interesse_enviar(uuid,uuid), public.gc_interesses_recebidos(), public.gc_interesse_tratar(uuid,uuid,text) from public, anon;
grant execute on function public.gc_interesse_enviar(uuid,uuid), public.gc_interesses_recebidos(), public.gc_interesse_tratar(uuid,uuid,text) to authenticated;
