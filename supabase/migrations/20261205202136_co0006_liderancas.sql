-- CO-0006: dicionário institucional de designações. Migração incremental e compatível.
-- 1) Classificação explícita principal/compartilhada nas lideranças ministeriais (nula = legado não classificado; acesso preservado).
-- 2) Resolvedor comum no servidor (designacoes_vigentes / lideranca_componente_vigente).
-- 3) Organograma (mapa_institucional) e Agenda (agenda_lideranca_campus) passam a reconhecer designações ministeriais vigentes.
-- Reversão: docs/homologacao-adendo-15-rc10.md §Reversão.

alter table genesis_private.ministerio_liderancas add column if not exists classe text;
alter table genesis_private.ministerio_liderancas drop constraint if exists ministerio_liderancas_classe_check;
alter table genesis_private.ministerio_liderancas add constraint ministerio_liderancas_classe_check
  check (classe is null or classe in ('principal','compartilhada'));
-- A01 §24 ("líder principal"): no máximo um líder principal vigente por componente e campus.
create unique index if not exists ministerio_liderancas_principal_vigente
  on genesis_private.ministerio_liderancas(campus_id,componente_id) where fim_em is null and classe='principal';

-- Resolvedor comum. natureza: lideranca | operacional | integrante. Não infere autoridade por título.
create or replace function genesis_private.designacoes_vigentes(campus_alvo uuid)
returns table(componente_id uuid, pessoa_id uuid, origem text, natureza text, classe text, desde timestamptz)
language sql stable security definer set search_path to ''
as $$
  select l.componente_id, l.pessoa_id, 'ministerio_liderancas', 'lideranca', l.classe, l.inicio_em
    from genesis_private.ministerio_liderancas l
   where l.campus_id=campus_alvo and l.inicio_em<=statement_timestamp() and l.fim_em is null
     and genesis_private.gc_genesiano(l.pessoa_id,campus_alvo)
  union all
  select m.componente_id, c.pessoa_id, 'connect_equipe',
         case c.papel when 'lider' then 'lideranca' when 'auxiliar' then 'operacional' else 'integrante' end, null, c.inicio_em
    from genesis_private.connect_equipe c join public.componentes_institucionais m on m.codigo='connect'
   where c.campus_id=campus_alvo and c.inicio_em<=statement_timestamp() and c.fim_em is null
     and genesis_private.gc_genesiano(c.pessoa_id,campus_alvo)
  union all
  select m.componente_id, e.pessoa_id, 'comunicacao_equipe',
         case e.papel when 'lider' then 'lideranca' else 'integrante' end, null, e.inicio
    from genesis_private.comunicacao_equipe e join public.componentes_institucionais m on m.codigo='midia'
   where e.campus_id=campus_alvo and e.inicio<=statement_timestamp() and e.fim is null
$$;
revoke all on function genesis_private.designacoes_vigentes(uuid) from public, anon, authenticated;

create or replace function genesis_private.lideranca_componente_vigente(pessoa uuid, campus_alvo uuid, componente uuid)
returns boolean language sql stable security definer set search_path to ''
as $$
  select exists(select 1 from genesis_private.designacoes_vigentes(campus_alvo) d
    where d.pessoa_id=pessoa and d.natureza='lideranca' and (componente is null or d.componente_id=componente))
$$;
revoke all on function genesis_private.lideranca_componente_vigente(uuid,uuid,uuid) from public, anon, authenticated;

-- Designação com classe (6º parâmetro opcional; chamadas de 5 argumentos nomeados continuam válidas).
drop function if exists public.ministerio_lideranca_definir(uuid,uuid,uuid,uuid,boolean);
create function public.ministerio_lideranca_definir(op uuid, campus uuid, componente uuid, pessoa uuid, ativo boolean, classe text default null)
returns uuid language plpgsql security definer set search_path to ''
as $function$
declare id uuid; atual genesis_private.ministerio_liderancas%rowtype; restricao text;
  cmd jsonb:=jsonb_build_array(campus,componente,pessoa,ativo)||case when classe is null then '[]'::jsonb else jsonb_build_array(classe) end;
begin
  if campus is null or componente is null or not genesis_private.curso_designador(campus,componente)
    or genesis_private.connect_pessoa()=pessoa
    or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Designação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null or (classe is not null and classe not in ('principal','compartilhada')) then
    raise exception 'Escolha uma designação válida' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('ministerio_lideranca_definir',op,cmd);
  if id is not null then return id; end if;
  select * into atual from genesis_private.ministerio_liderancas l
    where l.campus_id=campus and l.componente_id=componente and l.pessoa_id=pessoa and l.fim_em is null for update;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa,campus) then raise exception 'A pessoa precisa possuir vínculo ativo neste campus' using errcode='42501'; end if;
    if atual.designacao_id is not null then
      if classe is null or atual.classe is not distinct from classe then raise exception 'Liderança já ativa' using errcode='22023'; end if;
      -- Reclassificação: encerra a designação vigente e abre outra, preservando o histórico.
      update genesis_private.ministerio_liderancas l set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
        where l.designacao_id=atual.designacao_id;
    end if;
    begin
      insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe)
        values(campus,componente,pessoa,genesis_private.ator(),classe) returning designacao_id into id;
    exception when unique_violation then
      get stacked diagnostics restricao=constraint_name;
      if restricao='ministerio_liderancas_principal_vigente' then
        raise exception 'Já existe líder principal vigente neste componente e campus' using errcode='23505';
      end if;
      raise exception 'Liderança já ativa' using errcode='22023';
    end;
  else
    if atual.designacao_id is null then raise exception 'Liderança ativa não encontrada' using errcode='22023'; end if;
    update genesis_private.ministerio_liderancas l set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
      where l.designacao_id=atual.designacao_id returning designacao_id into id;
  end if;
  perform genesis_private.auditar('ministerio_lideranca_definir',op,cmd,'ministerio_lideranca',id,campus,null);
  return id;
end $function$;
revoke all on function public.ministerio_lideranca_definir(uuid,uuid,uuid,uuid,boolean,text) from public, anon;
grant execute on function public.ministerio_lideranca_definir(uuid,uuid,uuid,uuid,boolean,text) to authenticated, service_role;

-- Agenda: "Somente lideranças" reconhece também liderança ministerial e do Connect vigentes, com vínculo ativo no campus.
-- Auxiliar, integrante, outro campus e designação encerrada continuam fora (apenas leitura; nenhuma escrita é ampliada).
create or replace function genesis_private.agenda_lideranca_campus(campus_alvo uuid)
returns boolean language sql stable security definer set search_path to ''
as $function$
  select not genesis_private.modo_genesiano_ativo()
    and exists (
      select 1 from genesis_private.usuarios u where u.usuario_id=genesis_private.ator()
      and (
        exists (
          select 1 from genesis_private.liderancas_eixo l
          left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
          where l.pessoa_id=u.pessoa_id and l.inicio_em<=statement_timestamp()
            and (l.fim_em is null or l.fim_em>statement_timestamp())
            and ((v.campus_id=campus_alvo and v.pessoa_id=u.pessoa_id and v.inicio_em<=statement_timestamp()
              and (v.fim_em is null or v.fim_em>statement_timestamp()))
              or (l.vinculo_local_id is null and genesis_private.permite('ler',null)))
        ) or exists (
          select 1 from genesis_private.gc_liderancas l join genesis_private.gcs g using(gc_id)
          where l.pessoa_id=u.pessoa_id and g.campus_id=campus_alvo and g.ativo
            and l.inicio<=statement_timestamp() and l.fim is null
        ) or exists (
          select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes s on s.id=c.supervisao
          where c.coordenador=u.pessoa_id and c.campus_id=campus_alvo and c.fim is null and s.fim is null
            and c.inicio<=statement_timestamp()
        ) or exists (
          select 1 from genesis_private.gc_supervisoes s
          where u.pessoa_id in (s.pastor,s.supervisor) and s.campus_id=campus_alvo
            and s.inicio<=statement_timestamp() and s.fim is null
        ) or exists (
          select 1 from genesis_private.comunicacao_equipe e
          where e.pessoa_id=u.pessoa_id and e.campus_id=campus_alvo and e.papel='lider'
            and e.inicio<=statement_timestamp() and e.fim is null
        ) or genesis_private.lideranca_componente_vigente(u.pessoa_id,campus_alvo,null)
      )
    );
$function$;

-- Organograma: lideranças por componente a partir do resolvedor (nome e classe; sem dados pessoais adicionais).
create or replace function public.mapa_institucional(campus_alvo uuid)
returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare igreja public.campus%rowtype;
begin
  if not genesis_private.pode_consultar_mapa(campus_alvo) then
    raise exception 'Mapa indisponível para este campus' using errcode = '42501';
  end if;
  select * into strict igreja from public.campus where campus_id = campus_alvo;
  return jsonb_build_object(
    'eixos', coalesce((
      select jsonb_agg(jsonb_build_object(
        'eixo_id', e.eixo_id, 'nome', e.nome,
        'componentes', coalesce((
          select jsonb_agg(jsonb_build_object(
            'componente_id', m.componente_id, 'codigo', m.codigo, 'nome', m.nome,
            'tipo', m.tipo, 'idade_minima_servico', m.idade_minima_servico,
            'liderancas', coalesce((
              select jsonb_agg(jsonb_build_object('nome',x.nome,'classe',x.classe)
                order by case x.classe when 'principal' then 0 when 'compartilhada' then 1 else 2 end, x.nome)
              from (
                select distinct on (d.pessoa_id) p.nome, d.classe
                from genesis_private.designacoes_vigentes(campus_alvo) d join public.pessoas p on p.pessoa_id=d.pessoa_id
                where d.componente_id=m.componente_id and d.natureza='lideranca'
                order by d.pessoa_id, case d.classe when 'principal' then 0 when 'compartilhada' then 1 else 2 end
              ) x
            ),'[]'::jsonb)
          ) order by m.nome)
          from public.componentes_institucionais m where m.eixo_id = e.eixo_id
        ), '[]'::jsonb),
        'liderancas', coalesce((
          select jsonb_agg(jsonb_build_object('nome', p.nome, 'global', l.vinculo_local_id is null) order by p.nome)
          from genesis_private.liderancas_eixo l
          join public.pessoas p on p.pessoa_id = l.pessoa_id
          left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
          where l.eixo_id = e.eixo_id and l.inicio_em <= statement_timestamp()
            and (l.fim_em is null or l.fim_em > statement_timestamp())
            and (
              (v.campus_id = campus_alvo and v.pessoa_id = l.pessoa_id and v.inicio_em <= statement_timestamp()
                and (v.fim_em is null or v.fim_em > statement_timestamp()))
              or (l.vinculo_local_id is null and genesis_private.permite('ler', null))
            )
        ), '[]'::jsonb)
      ) order by e.ordem)
      from public.eixos e where e.organizacao_id = igreja.organizacao_id
    ), '[]'::jsonb),
    'processos', coalesce((
      select jsonb_agg(jsonb_build_object(
        'processo_id', p.processo_id, 'codigo', p.codigo, 'nome', p.nome, 'eixo_id', p.eixo_id,
        'versao', v.versao, 'edicao', v.edicao, 'estado', v.estado, 'conteudo', v.conteudo, 'publicado_em', v.publicado_em,
        'revisao_pendente', exists (
          select 1 from genesis_private.impactos_processos i
          where i.regra_codigo = p.codigo and i.situacao in ('necessita_revisao','em_revisao')
        )
      ) order by p.nome)
      from genesis_private.processos_institucionais p
      join lateral (
        select * from genesis_private.versoes_processo vr where vr.processo_id = p.processo_id
          and vr.estado in ('publicado','referencia') order by vr.versao desc limit 1
      ) v on true
      where p.organizacao_id = igreja.organizacao_id
        and (p.classificacao = 'genesianos' or genesis_private.permite('gestao', null))
    ), '[]'::jsonb),
    'edicao_united', genesis_private.permite('gestao', null)
  );
end;
$function$;

-- Cursos: a lista de lideranças do componente informa a classe.
create or replace function public.cursos_contexto(campus uuid)
returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare p uuid:=genesis_private.connect_pessoa(); lidera uuid[]; designa uuid[];
begin
  if p is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then return '{}'::jsonb; end if;
  select coalesce(array_agg(m.componente_id),'{}') into lidera from public.componentes_institucionais m where genesis_private.curso_lider(campus,m.componente_id);
  select coalesce(array_agg(m.componente_id),'{}') into designa from public.componentes_institucionais m where genesis_private.curso_designador(campus,m.componente_id);
  if cardinality(lidera)=0 and cardinality(designa)=0 and not exists(
    select 1 from genesis_private.curso_atuacoes a join genesis_private.curso_edicoes e using(edicao_id)
    where a.pessoa_id=p and a.removido_em is null and e.campus_id=campus and e.situacao<>'cancelada') then
    return '{}'::jsonb;
  end if;
  return jsonb_build_object(
    'componentes',coalesce((select jsonb_agg(jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,'eixo',e.nome,
        'lidera',m.componente_id=any(lidera),'designa',m.componente_id=any(designa),
        'liderancas',case when m.componente_id=any(designa) or m.componente_id=any(lidera) then coalesce((
          select jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa_id,'nome',pp.nome,'desde',l.inicio_em,'classe',l.classe)
            order by case l.classe when 'principal' then 0 when 'compartilhada' then 1 else 2 end, pp.nome)
          from genesis_private.ministerio_liderancas l join public.pessoas pp using(pessoa_id)
          where l.campus_id=campus and l.componente_id=m.componente_id and l.fim_em is null),'[]'::jsonb) end)
        order by e.ordem,m.nome)
      from public.componentes_institucionais m join public.eixos e using(eixo_id)
      where m.componente_id=any(lidera) or m.componente_id=any(designa)),'[]'::jsonb),
    'cursos',coalesce((select jsonb_agg(jsonb_build_object('curso_id',c.curso_id,'componente_id',c.componente_id,'titulo',c.titulo,
        'descricao',c.descricao,'permite_reposicao',c.permite_reposicao,'ativo',c.ativo,'versao',c.versao,
        'edicoes',coalesce((select jsonb_agg(jsonb_build_object('edicao_id',e.edicao_id,'identificacao',e.identificacao,'numero',e.numero,
            'situacao',e.situacao,'limite',e.limite,'publico',e.publico,
            'inscritos',(select count(*) from genesis_private.curso_inscricoes i where i.edicao_id=e.edicao_id and i.situacao='ativa'))
            order by e.criado_em desc)
          from genesis_private.curso_edicoes e where e.curso_id=c.curso_id and e.campus_id=campus),'[]'::jsonb))
        order by c.titulo)
      from genesis_private.cursos c where c.componente_id=any(lidera)),'[]'::jsonb),
    'atuacoes',coalesce((select jsonb_agg(distinct jsonb_build_object('edicao_id',e.edicao_id,'curso',c.titulo,'identificacao',e.identificacao,
        'situacao',e.situacao,'papel',genesis_private.curso_papel(e.edicao_id)))
      from genesis_private.curso_atuacoes a join genesis_private.curso_edicoes e using(edicao_id) join genesis_private.cursos c on c.curso_id=e.curso_id
      where a.pessoa_id=p and a.removido_em is null and e.campus_id=campus and e.situacao<>'cancelada'
        and not (c.componente_id=any(lidera))),'[]'::jsonb)
  );
end $function$;