-- DIR-NOMEACOES-GESTAO-20261207 · quarto perfil: Secretaria autorizada (SOL-RECONCILIACAO-SECRETARIA-APTIDOES-20261207,
-- decisões do Diretor de 07/12 10h09/10h11). A Secretaria do próprio campus nomeia liderança somente quando tiver permissão
-- específica. Master ou Gestor competente concede e revoga, com autenticador (TOTP recente) e auditoria. A permissão não cria
-- atribuição administrativa (atribuicoes_acesso) e não dá poderes de Master/Gestor: só a mesma nomeação local do Pastor local.
-- Identificação da Secretaria: vínculo ou liderança vigente no componente institucional 'secretaria' do mesmo campus,
-- conferido na concessão E em cada uso (quem sai da Secretaria ou do campus perde o efeito sem nova operação).

create table genesis_private.nomeacao_permissoes (
  permissao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  inicio_em timestamptz not null default statement_timestamp(),
  concedido_por uuid not null references genesis_private.usuarios(usuario_id),
  revogado_em timestamptz,
  revogado_por uuid references genesis_private.usuarios(usuario_id),
  check ((revogado_em is null) = (revogado_por is null)),
  check (revogado_em is null or revogado_em >= inicio_em)
);
create unique index nomeacao_permissoes_vigente on genesis_private.nomeacao_permissoes(campus_id,pessoa_id) where revogado_em is null;
alter table genesis_private.nomeacao_permissoes enable row level security;
revoke all on genesis_private.nomeacao_permissoes from public, anon, authenticated;

create function genesis_private.secretaria_do_campus(pessoa uuid, campus uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select pessoa is not null and campus is not null and genesis_private.gc_genesiano(pessoa,campus) and exists(
    select 1 from public.componentes_institucionais m where m.codigo='secretaria' and m.ativo and (
      exists(select 1 from genesis_private.ministerio_vinculos v where v.componente_id=m.componente_id and v.campus_id=campus
        and v.pessoa_id=pessoa and v.fim_em is null and v.inicio_em<=statement_timestamp())
      or exists(select 1 from genesis_private.ministerio_liderancas l where l.componente_id=m.componente_id and l.campus_id=campus
        and l.pessoa_id=pessoa and l.fim_em is null and l.inicio_em<=statement_timestamp())))
$$;
revoke all on function genesis_private.secretaria_do_campus(uuid,uuid) from public, anon, authenticated;

create function genesis_private.secretaria_nomeadora(pessoa uuid, campus uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select exists(select 1 from genesis_private.nomeacao_permissoes n join public.campus c using(campus_id)
    where n.campus_id=campus and n.pessoa_id=pessoa and n.revogado_em is null and n.inicio_em<=statement_timestamp() and c.ativo)
    and genesis_private.secretaria_do_campus(pessoa,campus)
$$;
revoke all on function genesis_private.secretaria_nomeadora(uuid,uuid) from public, anon, authenticated;

-- Quem nomeia no campus: Master/Gestor (pessoas_admin), Pastor local ou Secretaria com permissão específica vigente.
create or replace function genesis_private.lideranca_nomeador(campus uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select campus is not null and genesis_private.connect_pessoa() is not null
    and exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) and (
    genesis_private.pessoas_admin(campus)
    or ((genesis_private.base_funcao(campus,'pastor_responsavel')
         or genesis_private.secretaria_nomeadora(genesis_private.connect_pessoa(),campus))
      and not genesis_private.modo_genesiano_ativo()
      and coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false)
      and exists(select 1 from auth.sessions s where s.user_id=auth.uid() and s.id::text=auth.jwt()->>'session_id'
        and (s.not_after is null or s.not_after>statement_timestamp()))))
$$;

-- Quem concede/revoga a permissão: Master (qualquer campus) ou Gestor do campus. Pastor local e Secretaria não concedem.
create function genesis_private.secretaria_permissao_gestor(campus uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select campus is not null and genesis_private.pessoas_admin(campus)
$$;
revoke all on function genesis_private.secretaria_permissao_gestor(uuid) from public, anon, authenticated;

create function public.secretaria_nomeacao_definir(op uuid, campus uuid, pessoa uuid, ativo boolean) returns uuid
language plpgsql security definer set search_path='' as $function$
declare id uuid; atual uuid; eu uuid:=genesis_private.connect_pessoa(); cmd jsonb:=jsonb_build_array(campus,pessoa,ativo);
begin
  if campus is null or eu is null or eu=pessoa or not genesis_private.secretaria_permissao_gestor(campus) then
    raise exception 'Operação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null then raise exception 'Escolha uma ficha válida' using errcode='22023'; end if;
  perform genesis_private.exigir_totp_recente();
  id:=genesis_private.iniciar('secretaria_nomeacao_definir',op,cmd);
  if id is not null then return id; end if;
  select n.permissao_id into atual from genesis_private.nomeacao_permissoes n
    where n.campus_id=campus and n.pessoa_id=pessoa and n.revogado_em is null for update;
  if ativo then
    if atual is not null then raise exception 'Permissão já concedida' using errcode='22023'; end if;
    if not genesis_private.secretaria_do_campus(pessoa,campus) then
      raise exception 'A pessoa precisa integrar a Secretaria deste campus' using errcode='22023';
    end if;
    begin
      insert into genesis_private.nomeacao_permissoes(campus_id,pessoa_id,concedido_por)
        values(campus,pessoa,genesis_private.ator()) returning permissao_id into id;
    exception when unique_violation then raise exception 'Permissão já concedida' using errcode='22023';
    end;
  else
    if atual is null then raise exception 'Permissão vigente não encontrada' using errcode='22023'; end if;
    update genesis_private.nomeacao_permissoes n set revogado_em=clock_timestamp(),revogado_por=genesis_private.ator()
      where n.permissao_id=atual returning permissao_id into id;
  end if;
  perform genesis_private.auditar('secretaria_nomeacao_definir',op,cmd,'nomeacao_permissao',id,campus,null);
  return id;
end $function$;
revoke all on function public.secretaria_nomeacao_definir(uuid,uuid,uuid,boolean) from public, anon;
grant execute on function public.secretaria_nomeacao_definir(uuid,uuid,uuid,boolean) to authenticated;

-- Secretaria com permissão vigente entra no Modo Gestão (elegibilidade não concede leitura; cada operação mantém a guarda).
do $$ declare def text; begin
  def:=pg_get_functiondef('genesis_private.sessao_elegivel_para_modo'::regproc);
  if position('nomeacao_permissoes' in def)=0 then
    def:=replace(def,
      E'     or exists(select 1 from genesis_private.campus_responsaveis r join public.campus c using(campus_id)',
      E'     or exists(select 1 from genesis_private.nomeacao_permissoes n join public.campus c using(campus_id)\n'
      ||E'       where n.pessoa_id=u.pessoa_id and n.revogado_em is null and n.inicio_em<=statement_timestamp() and c.ativo\n'
      ||E'         and genesis_private.secretaria_do_campus(u.pessoa_id,n.campus_id))\n'
      ||E'     or exists(select 1 from genesis_private.campus_responsaveis r join public.campus c using(campus_id)');
    if position('nomeacao_permissoes' in def)=0 then raise exception 'sessao_elegivel_para_modo: ponto de inserção não encontrado'; end if;
    execute def;
  end if;
end $$;

-- Contexto da tela: acrescenta, só para Master/Gestor do campus, o bloco da permissão da Secretaria.
create or replace function public.nomeacoes_contexto(eixo uuid, campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $function$
declare eu uuid:=genesis_private.connect_pessoa(); global boolean; local boolean; gestor boolean;
begin
  if eu is null or eixo is null or not exists(select 1 from public.eixos e where e.eixo_id=eixo) then return jsonb_build_object('pode_nomear',false); end if;
  global:=genesis_private.permite('gestao',null);
  local:=campus is not null and genesis_private.lideranca_nomeador(campus);
  if not (local or (campus is null and global)) then return jsonb_build_object('pode_nomear',false); end if;
  gestor:=campus is not null and genesis_private.secretaria_permissao_gestor(campus);
  return jsonb_build_object('pode_nomear',true,'pode_global',global,'campus',campus,
    'pastores',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa_id,'nome',p.nome,'global',l.vinculo_local_id is null,'desde',l.inicio_em)
        order by l.vinculo_local_id is not null, p.nome)
      from genesis_private.liderancas_eixo l join public.pessoas p using(pessoa_id)
      left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
      where l.eixo_id=eixo and l.fim_em is null and l.inicio_em<=statement_timestamp()
        and (l.vinculo_local_id is null or (campus is not null and v.campus_id=campus))),'[]'::jsonb),
    'componentes',case when campus is null then '[]'::jsonb else coalesce((select jsonb_agg(jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,
        'liderancas',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa_id,'nome',p.nome,'classe',l.classe,'desde',l.inicio_em)
            order by case l.classe when 'principal' then 0 when 'compartilhada' then 1 else 2 end, p.nome)
          from genesis_private.ministerio_liderancas l join public.pessoas p using(pessoa_id)
          where l.campus_id=campus and l.componente_id=m.componente_id and l.fim_em is null),'[]'::jsonb)) order by m.nome)
      from public.componentes_institucionais m where m.eixo_id=eixo and m.ativo),'[]'::jsonb) end,
    'candidatos',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',p.nome) order by p.nome)
      from public.pessoas p where p.pessoa_id<>eu and (
        (campus is not null and genesis_private.gc_genesiano(p.pessoa_id,campus))
        or (campus is null and exists(select 1 from public.campus c where c.ativo and genesis_private.gc_genesiano(p.pessoa_id,c.campus_id))))),'[]'::jsonb),
    'secretaria',case when not gestor then null else jsonb_build_object(
      'permitidas',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',n.pessoa_id,'nome',p.nome,'desde',n.inicio_em,
          'na_secretaria',genesis_private.secretaria_do_campus(n.pessoa_id,campus)) order by p.nome)
        from genesis_private.nomeacao_permissoes n join public.pessoas p using(pessoa_id)
        where n.campus_id=campus and n.revogado_em is null),'[]'::jsonb),
      'elegiveis',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',p.nome) order by p.nome)
        from public.pessoas p where p.pessoa_id<>eu and genesis_private.secretaria_do_campus(p.pessoa_id,campus)
          and not exists(select 1 from genesis_private.nomeacao_permissoes n where n.campus_id=campus and n.pessoa_id=p.pessoa_id and n.revogado_em is null)),'[]'::jsonb)) end);
end $function$;
