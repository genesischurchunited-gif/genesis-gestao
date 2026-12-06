-- Worship B4 · A10 Complemento Worship integrado v1.0 §1 (Arquitetura 7f6249b).
-- Dois componentes ministeriais com IDs estáveis próprios no eixo Adoração & Presença.
-- O legado "Genesis Worship" (worship) é preservado com ID, nome e histórico e deixa de ser oferecido para novas operações.
-- Nada é movido, copiado ou apagado. Leituras históricas continuam pelo mesmo ID.
alter table public.componentes_institucionais add column if not exists ativo boolean not null default true;
comment on column public.componentes_institucionais.ativo is
  'false = preservado para leitura histórica e fora de novas operações (designação de liderança, funções, cursos, necessidades e mapa ativo).';

insert into public.componentes_institucionais(componente_id,eixo_id,codigo,nome,tipo,idade_minima_servico,ativo)
select x.id, w.eixo_id, x.codigo, x.nome, w.tipo, w.idade_minima_servico, true
  from public.componentes_institucionais w
  cross join (values ('ff160b88-232a-4970-a56a-5ec810261b32'::uuid,'worship_vocal','Worship Vocal'),
                     ('32ef9f62-8617-43ba-8fb0-b909ef2c6685'::uuid,'worship_instrumental','Worship Instrumental')) x(id,codigo,nome)
 where w.codigo='worship'
on conflict (componente_id) do nothing;

update public.componentes_institucionais set ativo=false where codigo='worship';

-- Funções: novas funções só em componente ativo.
create or replace function public.cadastrar_funcao_ministerial(op uuid, componente uuid, nome text)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare registro uuid; cmd jsonb:=jsonb_build_array(componente,btrim(nome));
begin
 if not genesis_private.permite('gestao',null) then raise exception 'Catálogo restrito à United' using errcode='42501'; end if;
 if not exists(select 1 from public.componentes_institucionais c where c.componente_id=componente and c.ativo) then
   raise exception 'Ministério preservado só para histórico; escolha um ministério ativo' using errcode='22023';
 end if;
 registro:=genesis_private.iniciar('cadastrar_funcao_ministerial',op,cmd);
 if registro is not null then return registro; end if;
 insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(componente,btrim(nome)) returning funcao_id into registro;
 perform genesis_private.auditar('cadastrar_funcao_ministerial',op,cmd,'funcao_ministerial',registro,null,null);
 return registro;
end;
$function$;

-- Liderança: nova designação ou reclassificação só em componente ativo; encerramento continua permitido no legado.
create or replace function public.ministerio_lideranca_definir(op uuid, campus uuid, componente uuid, pessoa uuid, ativo boolean, classe text default null::text)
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
  if ativo and not exists(select 1 from public.componentes_institucionais m where m.componente_id=componente and m.ativo) then
    raise exception 'Ministério preservado só para histórico; escolha um ministério ativo' using errcode='22023';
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

-- Cursos: novo curso só em componente ativo (edição de curso existente preservada).
create or replace function public.curso_salvar(op uuid, campus uuid, dados jsonb)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare id uuid:=nullif(dados->>'curso_id','')::uuid; atual genesis_private.cursos; componente uuid; cmd jsonb:=jsonb_build_array(campus,dados); previa uuid;
  nome_curso text:=btrim(coalesce(dados->>'titulo','')); texto text:=btrim(coalesce(dados->>'descricao',''));
begin
  if id is null then componente:=nullif(dados->>'componente_id','')::uuid;
  else select * into atual from genesis_private.cursos c where c.curso_id=id; componente:=atual.componente_id; end if;
  if componente is null or not genesis_private.curso_lider(campus,componente) then raise exception 'Curso indisponível' using errcode='42501'; end if;
  if id is null and not exists(select 1 from public.componentes_institucionais m where m.componente_id=componente and m.ativo) then
    raise exception 'Ministério preservado só para histórico; escolha um ministério ativo' using errcode='22023';
  end if;
  if char_length(nome_curso) not between 3 and 120 or char_length(texto)>2000 then raise exception 'Informe um título entre 3 e 120 caracteres' using errcode='22023'; end if;
  previa:=genesis_private.iniciar('curso_salvar',op,cmd);
  if previa is not null then return previa; end if;
  if atual.curso_id is null then
    insert into genesis_private.cursos(componente_id,titulo,descricao,permite_reposicao,criado_por)
      values(componente,nome_curso,texto,coalesce((dados->>'permite_reposicao')::boolean,false),genesis_private.ator()) returning curso_id into id;
    insert into genesis_private.curso_historico(curso_id,evento,depois,autor) values(id,'curso_criado',jsonb_build_object('titulo',nome_curso),genesis_private.ator());
  else
    if atual.versao<>coalesce((dados->>'versao')::int,-1) then raise exception 'O curso foi alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    update genesis_private.cursos c set titulo=nome_curso,descricao=texto,
      permite_reposicao=coalesce((dados->>'permite_reposicao')::boolean,c.permite_reposicao),ativo=coalesce((dados->>'ativo')::boolean,c.ativo),versao=c.versao+1
      where c.curso_id=id;
    insert into genesis_private.curso_historico(curso_id,evento,antes,depois,autor) values(id,'curso_alterado',
      jsonb_build_object('titulo',atual.titulo,'descricao',atual.descricao,'permite_reposicao',atual.permite_reposicao,'ativo',atual.ativo),
      jsonb_build_object('titulo',nome_curso,'descricao',texto,'permite_reposicao',coalesce((dados->>'permite_reposicao')::boolean,atual.permite_reposicao),'ativo',coalesce((dados->>'ativo')::boolean,atual.ativo)),
      genesis_private.ator());
  end if;
  perform genesis_private.auditar('curso_salvar',op,cmd,'curso',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Já existe um curso com este título neste ministério' using errcode='23505';
end $function$;

-- Cursos (contexto): o legado só aparece para designação enquanto tiver liderança vigente a encerrar.
create or replace function public.cursos_contexto(campus uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare p uuid:=genesis_private.connect_pessoa(); lidera uuid[]; designa uuid[];
begin
  if p is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then return '{}'::jsonb; end if;
  select coalesce(array_agg(m.componente_id),'{}') into lidera from public.componentes_institucionais m where genesis_private.curso_lider(campus,m.componente_id);
  select coalesce(array_agg(m.componente_id),'{}') into designa from public.componentes_institucionais m
    where genesis_private.curso_designador(campus,m.componente_id)
      and (m.ativo or exists(select 1 from genesis_private.ministerio_liderancas l where l.campus_id=campus and l.componente_id=m.componente_id and l.fim_em is null));
  if cardinality(lidera)=0 and cardinality(designa)=0 and not exists(
    select 1 from genesis_private.curso_atuacoes a join genesis_private.curso_edicoes e using(edicao_id)
    where a.pessoa_id=p and a.removido_em is null and e.campus_id=campus and e.situacao<>'cancelada') then
    return '{}'::jsonb;
  end if;
  return jsonb_build_object(
    'componentes',coalesce((select jsonb_agg(jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,'eixo',e.nome,'ativo',m.ativo,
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

-- Escalas: funções oferecidas para necessidades só de componentes ativos (necessidades já gravadas continuam lidas).
create or replace function public.escala_planejamento(campus_alvo uuid, ocorrencia uuid, dia date)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare item jsonb;
begin
 if not genesis_private.pode_gerir_agenda(campus_alvo) then raise exception 'Planejamento indisponível' using errcode='42501'; end if;
 item:=genesis_private.agenda_resolver(campus_alvo,ocorrencia,dia);
 if item is null or item->>'fonte' not in ('agenda','igrejas') then
   raise exception 'Ocorrência indisponível' using errcode='22023';
 end if;
 return jsonb_build_object('editavel',item->>'estado' not in ('cancelada','realizada'),
   'funcoes',coalesce((select jsonb_agg(jsonb_build_object('id',f.funcao_id,'nome',f.nome,'ministerio',m.nome) order by m.nome,f.nome)
     from genesis_private.funcoes_ministeriais f join public.componentes_institucionais m using(componente_id)
     join public.eixos e using(eixo_id) join public.campus c using(organizacao_id)
     where f.ativo and m.ativo and c.campus_id=campus_alvo),'[]'::jsonb),
   'necessidades',coalesce((select jsonb_agg(to_jsonb(n)) from (
     select distinct on(v.funcao_id) v.funcao_id,v.versao,v.vagas,v.observacao
     from genesis_private.escala_necessidades v where v.ocorrencia_id=ocorrencia and v.campus_id=campus_alvo
     order by v.funcao_id,v.versao desc
   ) n),'[]'::jsonb));
end;
$function$;

-- Mapa institucional: apresentação ativa sem o legado (25 componentes operacionais, seis eixos).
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
          from public.componentes_institucionais m where m.eixo_id = e.eixo_id and m.ativo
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
