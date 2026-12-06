-- Worship B1 · vínculo ministerial e funções atribuídas (A05 §§21–24, A01 §§12, 15–16; A10 Complemento Worship integrado v1.0, deliberação 6; matriz W03).
-- Genérico por componente ativo. Sem candidatura, fila ou vínculo automático. Histórico preservado (encerramento, nunca exclusão).
create table genesis_private.ministerio_vinculos (
  vinculo_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  componente_id uuid not null references public.componentes_institucionais(componente_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  encerrado_por uuid references genesis_private.usuarios(usuario_id),
  motivo_encerramento text,
  -- A01 §15: vinculação após alinhamento pastoral e registro da concordância do Genesiano (declarados por quem vincula).
  concordancia_registrada boolean not null check (concordancia_registrada),
  alinhamento_pastoral boolean not null check (alinhamento_pastoral),
  check (fim_em is null or (fim_em>=inicio_em and encerrado_por is not null and char_length(btrim(motivo_encerramento)) between 3 and 500))
);
create unique index ministerio_vinculos_vigente on genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id) where fim_em is null;
create index ministerio_vinculos_pessoa on genesis_private.ministerio_vinculos(pessoa_id);

create table genesis_private.ministerio_vinculo_funcoes (
  atribuicao_id uuid primary key default gen_random_uuid(),
  vinculo_id uuid not null references genesis_private.ministerio_vinculos(vinculo_id),
  funcao_id uuid not null references genesis_private.funcoes_ministeriais(funcao_id),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  encerrado_por uuid references genesis_private.usuarios(usuario_id),
  check (fim_em is null or (fim_em>=inicio_em and encerrado_por is not null))
);
create unique index ministerio_vinculo_funcoes_vigente on genesis_private.ministerio_vinculo_funcoes(vinculo_id,funcao_id) where fim_em is null;
create index ministerio_vinculo_funcoes_funcao on genesis_private.ministerio_vinculo_funcoes(funcao_id);

alter table genesis_private.ministerio_vinculos enable row level security;
alter table genesis_private.ministerio_vinculo_funcoes enable row level security;
revoke all on genesis_private.ministerio_vinculos, genesis_private.ministerio_vinculo_funcoes from public, anon, authenticated;

-- Quem vincula e atribui funções (A01 §15): líder principal do ministério no campus, ou admin do campus, gestão United
-- e liderança local do eixo competente (curso_designador). Liderança compartilhada não vincula nesta versão: as "atribuições
-- aprovadas" para ela não estão definidas para vinculação (pendência registrada).
create or replace function genesis_private.ministerio_gestor_equipe(campus uuid, componente uuid)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select genesis_private.connect_pessoa() is not null and campus is not null and componente is not null and (
    genesis_private.curso_designador(campus,componente)
    or exists(select 1 from genesis_private.ministerio_liderancas l
      where l.campus_id=campus and l.componente_id=componente and l.pessoa_id=genesis_private.connect_pessoa()
        and l.classe='principal' and l.fim_em is null and l.inicio_em<=statement_timestamp()
        and genesis_private.gc_genesiano(l.pessoa_id,campus)))
$function$;

-- Quem consulta a equipe: quem gere, e qualquer liderança vigente do ministério (principal, compartilhada ou legado sem classe).
-- A05 §11: sem acesso automático à equipe de outros ministérios.
create or replace function genesis_private.ministerio_leitor_equipe(campus uuid, componente uuid)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select genesis_private.ministerio_gestor_equipe(campus,componente)
    or genesis_private.lideranca_componente_vigente(genesis_private.connect_pessoa(),campus,componente)
$function$;
revoke all on function genesis_private.ministerio_gestor_equipe(uuid,uuid), genesis_private.ministerio_leitor_equipe(uuid,uuid) from public, anon, authenticated;

create or replace function public.ministerio_vinculo_definir(op uuid, campus uuid, componente uuid, pessoa uuid, ativo boolean,
  concordancia boolean default null, alinhamento boolean default null, motivo text default null)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare id uuid; atual genesis_private.ministerio_vinculos%rowtype;
  cmd jsonb:=jsonb_build_array(campus,componente,pessoa,ativo,concordancia,alinhamento,nullif(btrim(motivo),''));
begin
  if not coalesce(genesis_private.ministerio_gestor_equipe(campus,componente),false)
    or genesis_private.connect_pessoa()=pessoa
    or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Vinculação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null then raise exception 'Escolha um vínculo válido' using errcode='22023'; end if;
  if ativo then
    if not exists(select 1 from public.componentes_institucionais m where m.componente_id=componente and m.ativo) then
      raise exception 'Ministério preservado só para histórico; escolha um ministério ativo' using errcode='22023';
    end if;
    if concordancia is not true or alinhamento is not true then
      raise exception 'Registre o alinhamento pastoral e a concordância do Genesiano antes de vincular' using errcode='22023';
    end if;
  elsif char_length(btrim(coalesce(motivo,''))) not between 3 and 500 then
    raise exception 'Informe o motivo do encerramento (3 a 500 caracteres)' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('ministerio_vinculo_definir',op,cmd);
  if id is not null then return id; end if;
  select * into atual from genesis_private.ministerio_vinculos v
    where v.campus_id=campus and v.componente_id=componente and v.pessoa_id=pessoa and v.fim_em is null for update;
  if ativo then
    if atual.vinculo_id is not null then raise exception 'Vínculo já ativo' using errcode='22023'; end if;
    if not genesis_private.gc_genesiano(pessoa,campus) then
      raise exception 'A pessoa precisa ser Genesiana com vínculo ativo neste campus' using errcode='22023';
    end if;
    -- A05 §24 e A01 §16: batismo reconhecido é obrigatório para vínculo ministerial (não batizado só serve pontualmente).
    if not exists(select 1 from genesis_private.batismos b where b.pessoa_id=pessoa) then
      raise exception 'Batismo reconhecido é obrigatório para o vínculo ministerial' using errcode='22023';
    end if;
    begin
      insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
        values(campus,componente,pessoa,genesis_private.ator(),true,true) returning vinculo_id into id;
    exception when unique_violation then raise exception 'Vínculo já ativo' using errcode='22023';
    end;
  else
    if atual.vinculo_id is null then raise exception 'Vínculo ativo não encontrado' using errcode='22023'; end if;
    update genesis_private.ministerio_vinculo_funcoes f set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
      where f.vinculo_id=atual.vinculo_id and f.fim_em is null;
    update genesis_private.ministerio_vinculos v set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator(),motivo_encerramento=btrim(motivo)
      where v.vinculo_id=atual.vinculo_id returning vinculo_id into id;
  end if;
  perform genesis_private.auditar('ministerio_vinculo_definir',op,cmd,'ministerio_vinculo',id,campus,null);
  return id;
end $function$;

create or replace function public.ministerio_funcao_atribuir(op uuid, campus uuid, componente uuid, pessoa uuid, funcao uuid, ativo boolean)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare id uuid; vinc uuid; atual uuid; cmd jsonb:=jsonb_build_array(campus,componente,pessoa,funcao,ativo);
begin
  if not coalesce(genesis_private.ministerio_gestor_equipe(campus,componente),false)
    or genesis_private.connect_pessoa()=pessoa then
    raise exception 'Atribuição indisponível' using errcode='42501';
  end if;
  if pessoa is null or funcao is null or ativo is null then raise exception 'Escolha uma função válida' using errcode='22023'; end if;
  -- A05 §22: função do catálogo institucional do próprio ministério; sem catálogo paralelo.
  if ativo and not exists(select 1 from genesis_private.funcoes_ministeriais f join public.componentes_institucionais m using(componente_id)
      where f.funcao_id=funcao and f.componente_id=componente and f.ativo and m.ativo) then
    raise exception 'Função indisponível neste ministério' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('ministerio_funcao_atribuir',op,cmd);
  if id is not null then return id; end if;
  select v.vinculo_id into vinc from genesis_private.ministerio_vinculos v
    where v.campus_id=campus and v.componente_id=componente and v.pessoa_id=pessoa and v.fim_em is null for update;
  -- A05 §21: função só para integrante com vínculo ativo; atribuir função não cria vínculo.
  if vinc is null then raise exception 'A pessoa precisa de vínculo ativo neste ministério' using errcode='22023'; end if;
  select f.atribuicao_id into atual from genesis_private.ministerio_vinculo_funcoes f where f.vinculo_id=vinc and f.funcao_id=funcao and f.fim_em is null;
  if ativo then
    if atual is not null then raise exception 'Função já atribuída' using errcode='22023'; end if;
    begin
      insert into genesis_private.ministerio_vinculo_funcoes(vinculo_id,funcao_id,autor) values(vinc,funcao,genesis_private.ator()) returning atribuicao_id into id;
    exception when unique_violation then raise exception 'Função já atribuída' using errcode='22023';
    end;
  else
    if atual is null then raise exception 'Função atribuída não encontrada' using errcode='22023'; end if;
    update genesis_private.ministerio_vinculo_funcoes f set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
      where f.atribuicao_id=atual returning atribuicao_id into id;
  end if;
  perform genesis_private.auditar('ministerio_funcao_atribuir',op,cmd,'ministerio_vinculo_funcao',id,campus,null);
  return id;
end $function$;

-- Equipe do ministério no campus. Leitura para quem gere e lideranças vigentes do ministério; candidatos só para quem gere
-- (nome e se há batismo reconhecido; nenhum outro dado pessoal). Sem dados pastorais.
create or replace function public.ministerio_equipe(campus uuid, componente uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare gestor boolean;
begin
  if not coalesce(genesis_private.ministerio_leitor_equipe(campus,componente),false)
    or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Equipe indisponível' using errcode='42501';
  end if;
  gestor:=genesis_private.ministerio_gestor_equipe(campus,componente);
  return jsonb_build_object(
    'componente',(select jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,'ativo',m.ativo,'eixo',e.nome)
      from public.componentes_institucionais m join public.eixos e using(eixo_id) where m.componente_id=componente),
    'pode_gerir',gestor,
    'funcoes',coalesce((select jsonb_agg(jsonb_build_object('funcao_id',f.funcao_id,'nome',f.nome) order by f.nome)
      from genesis_private.funcoes_ministeriais f where f.componente_id=componente and f.ativo),'[]'::jsonb),
    'integrantes',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',v.pessoa_id,'nome',p.nome,'desde',v.inicio_em,
        'funcoes',coalesce((select jsonb_agg(jsonb_build_object('funcao_id',f.funcao_id,'nome',fm.nome,'desde',f.inicio_em) order by fm.nome)
          from genesis_private.ministerio_vinculo_funcoes f join genesis_private.funcoes_ministeriais fm using(funcao_id)
          where f.vinculo_id=v.vinculo_id and f.fim_em is null),'[]'::jsonb)) order by p.nome,p.pessoa_id)
      from genesis_private.ministerio_vinculos v join public.pessoas p using(pessoa_id)
      where v.campus_id=campus and v.componente_id=componente and v.fim_em is null),'[]'::jsonb),
    'historico',case when gestor then coalesce((select jsonb_agg(jsonb_build_object('nome',p.nome,'inicio',v.inicio_em,'fim',v.fim_em,'motivo',v.motivo_encerramento)
        order by v.fim_em desc)
      from genesis_private.ministerio_vinculos v join public.pessoas p using(pessoa_id)
      where v.campus_id=campus and v.componente_id=componente and v.fim_em is not null),'[]'::jsonb) else '[]'::jsonb end,
    'candidatos',case when gestor then coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',p.nome,
        'batismo',exists(select 1 from genesis_private.batismos b where b.pessoa_id=p.pessoa_id)) order by p.nome,p.pessoa_id)
      from public.pessoas p
      where genesis_private.gc_genesiano(p.pessoa_id,campus) and p.pessoa_id<>genesis_private.connect_pessoa()
        and not exists(select 1 from genesis_private.ministerio_vinculos v where v.pessoa_id=p.pessoa_id and v.campus_id=campus
          and v.componente_id=componente and v.fim_em is null)),'[]'::jsonb) else '[]'::jsonb end);
end $function$;

-- Ministérios cuja equipe o usuário pode abrir neste campus (para a navegação).
create or replace function public.ministerio_equipes_contexto(campus uuid)
 returns jsonb language sql stable security definer set search_path to ''
as $function$
  select coalesce(jsonb_agg(jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,'eixo',e.nome,
      'pode_gerir',genesis_private.ministerio_gestor_equipe(campus,m.componente_id)) order by e.ordem,m.nome),'[]'::jsonb)
  from public.componentes_institucionais m join public.eixos e using(eixo_id)
  where m.ativo and genesis_private.ministerio_leitor_equipe(campus,m.componente_id)
    and exists(select 1 from public.campus c where c.campus_id=campus and c.ativo and c.organizacao_id=e.organizacao_id)
$function$;

revoke all on function public.ministerio_vinculo_definir(uuid,uuid,uuid,uuid,boolean,boolean,boolean,text),
  public.ministerio_funcao_atribuir(uuid,uuid,uuid,uuid,uuid,boolean),
  public.ministerio_equipe(uuid,uuid), public.ministerio_equipes_contexto(uuid) from public, anon;
grant execute on function public.ministerio_vinculo_definir(uuid,uuid,uuid,uuid,boolean,boolean,boolean,text),
  public.ministerio_funcao_atribuir(uuid,uuid,uuid,uuid,uuid,boolean),
  public.ministerio_equipe(uuid,uuid), public.ministerio_equipes_contexto(uuid) to authenticated;
