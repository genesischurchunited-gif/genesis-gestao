-- DIR-TRILHA-FECHAMENTO-20261209 · deltas de servidor independentes do visual (A15-12 a 16/21).
-- (1) Inscrição na Trilha restrita a pessoa com ficha aprovada no campus, sem exigir o Connect; inscrições antigas preservadas.
-- (2) Mentor designado pela liderança da Trilha; a falta de mentor é pendência de acompanhamento, não bloqueia inscrição.
-- (3) Conclusão integral registrada (data e atendimento), sem liberar outra etapa institucional.
-- (4) Linha do tempo única da Trilha (mesma fonte para painel, Minha Trilha, Minha Jornada e futura ficha pessoal).
-- (6) Trilha segue o motor de Cursos (mesmas turmas, inscrições, aulas e presenças); nada é duplicado.
-- Reversão: supabase/homologacao/reverter-trilha-fechamento.sql.

-- Ficha aprovada: cadastro pessoal registrado e vínculo ativo no campus. Fonte única para Batismo e Trilha.
create or replace function genesis_private.ficha_aprovada(p_pessoa uuid, p_campus uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select p_pessoa is not null and exists(select 1 from genesis_private.cadastro_pessoal d where d.pessoa_id=p_pessoa)
    and genesis_private.batismo_no_campus(p_pessoa,p_campus)
$$;
create or replace function genesis_private.batismo_ficha_aprovada(p_pessoa uuid, p_campus uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select genesis_private.ficha_aprovada(p_pessoa,p_campus)
$$;

create table genesis_private.trilha_mentorias (
  mentoria_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid references public.pessoas(pessoa_id),
  contato_id uuid references genesis_private.connect_contatos(contato_id),
  mentor_pessoa_id uuid not null references public.pessoas(pessoa_id),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz,
  criado_por uuid,
  encerrado_por uuid,
  constraint trilha_mentorias_alvo check (num_nonnulls(pessoa_id,contato_id)=1),
  constraint trilha_mentorias_proprio check (mentor_pessoa_id is distinct from pessoa_id)
);
create unique index trilha_mentorias_ativa on genesis_private.trilha_mentorias(campus_id,coalesce(pessoa_id,contato_id)) where fim_em is null;
alter table genesis_private.trilha_mentorias enable row level security;
revoke all on table genesis_private.trilha_mentorias from public, anon, authenticated;

create table genesis_private.trilha_conclusoes (
  conclusao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid references public.pessoas(pessoa_id),
  contato_id uuid references genesis_private.connect_contatos(contato_id),
  atendimento_id uuid references genesis_private.gabinete_atendimentos(atendimento_id),
  concluida_em timestamptz not null,
  registrado_em timestamptz not null default statement_timestamp(),
  registrado_por uuid,
  constraint trilha_conclusoes_alvo check (num_nonnulls(pessoa_id,contato_id)=1)
);
create unique index trilha_conclusoes_unica on genesis_private.trilha_conclusoes(coalesce(pessoa_id,contato_id));
alter table genesis_private.trilha_conclusoes enable row level security;
revoke all on table genesis_private.trilha_conclusoes from public, anon, authenticated;

create table genesis_private.trilha_historico (
  evento_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid references public.pessoas(pessoa_id),
  contato_id uuid references genesis_private.connect_contatos(contato_id),
  evento text not null check (evento in ('mentor_designado','mentor_encerrado','concluida')),
  dados jsonb not null default '{}'::jsonb,
  autor uuid,
  registrado_em timestamptz not null default statement_timestamp(),
  constraint trilha_historico_alvo check (num_nonnulls(pessoa_id,contato_id)=1)
);
create index trilha_historico_alvo_idx on genesis_private.trilha_historico(coalesce(pessoa_id,contato_id),registrado_em);
alter table genesis_private.trilha_historico enable row level security;
revoke all on table genesis_private.trilha_historico from public, anon, authenticated;

-- Mentor ativo de um participante (pessoa ou contato antigo).
create or replace function genesis_private.trilha_mentor(p_pessoa uuid, p_contato uuid, p_campus uuid) returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('pessoa_id',m.mentor_pessoa_id,'nome',x.nome,'desde',m.inicio_em)
  from genesis_private.trilha_mentorias m join public.pessoas x on x.pessoa_id=m.mentor_pessoa_id
  where m.fim_em is null and m.campus_id=p_campus
    and ((p_pessoa is not null and m.pessoa_id=p_pessoa) or (p_contato is not null and m.contato_id=p_contato))
  limit 1
$$;

create or replace function genesis_private.trilha_situacao(p_pessoa uuid, p_contato uuid, p_campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_aulas smallint[]:=genesis_private.trilha_aulas(p_pessoa,p_contato); g genesis_private.gabinete_atendimentos;
  v_termo boolean:=genesis_private.trilha_termo(p_pessoa); v_fase text; v_mentor jsonb; v_concl timestamptz;
begin
  g:=genesis_private.gabinete_do(p_pessoa,p_contato);
  v_fase:=case
    when cardinality(v_aulas)=0 then 'nao_iniciou'
    when cardinality(v_aulas)=1 then 'uma'
    when cardinality(v_aulas)=2 then 'duas'
    when g.situacao='realizado' and v_termo then 'concluida'
    when g.situacao='agendado' then 'gabinete_agendado'
    else 'aguarda_gabinete' end;
  v_mentor:=genesis_private.trilha_mentor(p_pessoa,p_contato,p_campus);
  select c.concluida_em into v_concl from genesis_private.trilha_conclusoes c
    where (p_pessoa is not null and c.pessoa_id=p_pessoa) or (p_contato is not null and c.contato_id=p_contato) limit 1;
  return jsonb_build_object('aulas',to_jsonb(v_aulas),'termo',v_termo,'fase',v_fase,
    'gabinete',case when g.atendimento_id is null then null else jsonb_build_object('id',g.atendimento_id,'situacao',g.situacao,
      'versao',g.versao,'pastor',(select x.nome from public.pessoas x where x.pessoa_id=g.pastor_id),'pastor_id',g.pastor_id,
      'inicio',(select a.inicio_local from genesis_private.agenda_atividades a where a.atividade_id=g.atividade_id),
      'realizado_em',g.realizado_em) end,
    'excecao_trilha',genesis_private.trilha_excecao(p_pessoa,p_campus,'trilha'),
    'dispensa_gabinete',genesis_private.trilha_excecao(p_pessoa,p_campus,'gabinete'),
    'concluida',v_fase='concluida','concluida_em',v_concl,
    'mentor',v_mentor,'sem_mentor',v_mentor is null and v_fase<>'concluida');
end $$;

-- Registro da conclusão integral: só quando a situação derivada já é 'concluida'. Não altera nenhuma outra etapa.
create or replace function genesis_private.trilha_registrar_conclusao(p_pessoa uuid, p_contato uuid, p_campus uuid, p_atendimento uuid, p_quando timestamptz)
returns void language plpgsql security definer set search_path to '' as $$
declare v_id uuid;
begin
  if p_campus is null or num_nonnulls(p_pessoa,p_contato)<>1 then return; end if;
  if genesis_private.trilha_situacao(p_pessoa,p_contato,p_campus)->>'fase'<>'concluida' then return; end if;
  insert into genesis_private.trilha_conclusoes(campus_id,pessoa_id,contato_id,atendimento_id,concluida_em,registrado_por)
    values(p_campus,p_pessoa,p_contato,p_atendimento,coalesce(p_quando,statement_timestamp()),genesis_private.ator())
    on conflict do nothing returning conclusao_id into v_id;
  if v_id is not null then
    insert into genesis_private.trilha_historico(campus_id,pessoa_id,contato_id,evento,dados,autor)
      values(p_campus,p_pessoa,p_contato,'concluida',jsonb_build_object('atendimento',p_atendimento,'concluida_em',coalesce(p_quando,statement_timestamp())),genesis_private.ator());
  end if;
end $$;

create or replace function genesis_private.trilha_conclusao_gatilho() returns trigger
language plpgsql security definer set search_path to '' as $$
declare v_pessoa uuid;
begin
  if new.situacao='realizado' and old.situacao is distinct from 'realizado' then
    v_pessoa:=coalesce(new.pessoa_id,(select c.pessoa_id from genesis_private.connect_contatos c where c.contato_id=new.contato_id));
    perform genesis_private.trilha_registrar_conclusao(v_pessoa,case when v_pessoa is null then new.contato_id end,new.campus_id,new.atendimento_id,new.realizado_em);
  end if;
  return new;
end $$;
create trigger trilha_conclusao after update of situacao on genesis_private.gabinete_atendimentos
  for each row execute function genesis_private.trilha_conclusao_gatilho();

-- Conclusões anteriores (homologação): registra com a data do Gabinete realizado.
do $$
declare g record; v_pessoa uuid;
begin
  for g in select * from genesis_private.gabinete_atendimentos a where a.situacao='realizado' loop
    v_pessoa:=coalesce(g.pessoa_id,(select c.pessoa_id from genesis_private.connect_contatos c where c.contato_id=g.contato_id));
    perform genesis_private.trilha_registrar_conclusao(v_pessoa,case when v_pessoa is null then g.contato_id end,g.campus_id,g.atendimento_id,g.realizado_em);
  end loop;
end $$;

-- Linha do tempo da Trilha: presenças (aula do currículo, turma, reposição), Termo, Gabinete (sem parecer), mentoria e conclusão.
create or replace function genesis_private.trilha_linha_tempo(p_pessoa uuid, p_contato uuid) returns jsonb
language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(x order by x->>'quando'),'[]'::jsonb) from (
    select jsonb_build_object('quando',pr.registrado_em,'evento','aula','aula',tc.numero,'turma',e.identificacao,'edicao_id',e.edicao_id,
        'reposicao',pr.reposicao) x
      from genesis_private.curso_presencas pr
      join genesis_private.curso_aulas au on au.aula_id=pr.aula_id
      join genesis_private.curso_edicoes e on e.edicao_id=au.edicao_id
      join genesis_private.trilha_curriculo tc on tc.curso_id=e.curso_id and tc.chave=au.chave
      where (p_pessoa is not null and (pr.pessoa_id=p_pessoa
          or pr.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=p_pessoa)))
        or (p_contato is not null and pr.contato_id=p_contato)
    union all
    select jsonb_build_object('quando',a.aceito_em,'evento','termo')
      from genesis_private.aceites_lgpd a join genesis_private.termos_lgpd t on t.termo_id=a.termo_id
      where p_pessoa is not null and a.pessoa_id=p_pessoa and t.finalidade='genesiano'
    union all
    select jsonb_build_object('quando',h.registrado_em,'evento','gabinete_'||h.evento,
        'pastor',(select x.nome from public.pessoas x where x.pessoa_id=nullif(h.dados->>'pastor','')::uuid))
      from genesis_private.gabinete_historico h join genesis_private.gabinete_atendimentos g on g.atendimento_id=h.atendimento_id
      where (p_pessoa is not null and (g.pessoa_id=p_pessoa
          or g.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=p_pessoa)))
        or (p_contato is not null and g.contato_id=p_contato)
    union all
    select jsonb_build_object('quando',h.registrado_em,'evento',h.evento,
        'mentor',(select x.nome from public.pessoas x where x.pessoa_id=nullif(h.dados->>'mentor','')::uuid),
        'autor',(select x.nome from genesis_private.usuarios u join public.pessoas x using(pessoa_id) where u.usuario_id=h.autor))
      from genesis_private.trilha_historico h
      where (p_pessoa is not null and h.pessoa_id=p_pessoa) or (p_contato is not null and h.contato_id=p_contato)
  ) s
$$;

-- Designação de mentor pela liderança da Trilha do campus. mentor nulo encerra a designação ativa.
create or replace function public.trilha_mentor_definir(op uuid, campus uuid, pessoa uuid, contato uuid, mentor uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,pessoa,contato,mentor); v_previa uuid; v_atual genesis_private.trilha_mentorias; v_id uuid;
begin
  if campus is null or not genesis_private.trilha_lider(campus) then raise exception 'Designação indisponível' using errcode='42501'; end if;
  if num_nonnulls(pessoa,contato)<>1 then raise exception 'Informe o participante' using errcode='22023'; end if;
  if not exists(select 1 from genesis_private.curso_inscricoes i join genesis_private.curso_edicoes e on e.edicao_id=i.edicao_id
      join genesis_private.cursos k on k.curso_id=e.curso_id and k.componente_id=genesis_private.trilha_componente()
      where e.campus_id=campus and ((pessoa is not null and i.pessoa_id=pessoa) or (contato is not null and i.contato_id=contato))) then
    raise exception 'Participante sem inscrição na Trilha deste campus' using errcode='22023';
  end if;
  if mentor is not null and (mentor is not distinct from pessoa or not genesis_private.gc_genesiano(mentor,campus)) then
    raise exception 'O mentor deve ser um Genesiano deste campus e distinto do participante' using errcode='22023';
  end if;
  v_previa:=genesis_private.iniciar('trilha_mentor_definir',op,cmd);
  if v_previa is not null then return v_previa; end if;
  select * into v_atual from genesis_private.trilha_mentorias m where m.campus_id=campus and m.fim_em is null
    and ((pessoa is not null and m.pessoa_id=pessoa) or (contato is not null and m.contato_id=contato)) for update;
  if v_atual.mentoria_id is not null and v_atual.mentor_pessoa_id is not distinct from mentor then
    raise exception 'Este mentor já está designado' using errcode='23505';
  end if;
  if v_atual.mentoria_id is null and mentor is null then raise exception 'Não há mentor designado' using errcode='22023'; end if;
  if v_atual.mentoria_id is not null then
    update genesis_private.trilha_mentorias m set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator() where m.mentoria_id=v_atual.mentoria_id;
    insert into genesis_private.trilha_historico(campus_id,pessoa_id,contato_id,evento,dados,autor)
      values(campus,pessoa,contato,'mentor_encerrado',jsonb_build_object('mentor',v_atual.mentor_pessoa_id),genesis_private.ator());
    v_id:=v_atual.mentoria_id;
  end if;
  if mentor is not null then
    insert into genesis_private.trilha_mentorias(campus_id,pessoa_id,contato_id,mentor_pessoa_id,criado_por)
      values(campus,pessoa,contato,mentor,genesis_private.ator()) returning mentoria_id into v_id;
    insert into genesis_private.trilha_historico(campus_id,pessoa_id,contato_id,evento,dados,autor)
      values(campus,pessoa,contato,'mentor_designado',jsonb_build_object('mentor',mentor),genesis_private.ator());
  end if;
  perform genesis_private.auditar('trilha_mentor_definir',op,cmd,'trilha_mentoria',v_id,campus,null);
  return v_id;
end $$;

-- Histórico de um participante para quem já acompanha a Trilha do campus (mesma autorização do painel).
create or replace function public.trilha_historico(campus uuid, pessoa uuid, contato uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_eu uuid:=genesis_private.connect_pessoa();
begin
  if v_eu is null or campus is null or num_nonnulls(pessoa,contato)<>1
    or not (genesis_private.trilha_lider(campus) or genesis_private.gabinete_pastor(campus,v_eu) or coalesce(genesis_private.pessoas_admin(campus),false)) then
    raise exception 'Histórico indisponível' using errcode='42501';
  end if;
  if not exists(select 1 from genesis_private.curso_inscricoes i join genesis_private.curso_edicoes e on e.edicao_id=i.edicao_id
      join genesis_private.cursos k on k.curso_id=e.curso_id and k.componente_id=genesis_private.trilha_componente()
      where e.campus_id=campus and ((pessoa is not null and i.pessoa_id=pessoa) or (contato is not null and i.contato_id=contato)))
    and not exists(select 1 from genesis_private.gabinete_atendimentos g where g.campus_id=campus
      and ((pessoa is not null and g.pessoa_id=pessoa) or (contato is not null and g.contato_id=contato))) then
    raise exception 'Histórico indisponível' using errcode='42501';
  end if;
  return genesis_private.trilha_linha_tempo(pessoa,contato);
end $$;

-- Curso: Trilha exige pessoa com ficha aprovada no campus; contato do Connect não é inscrito diretamente.
create or replace function public.curso_inscrever(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; eu uuid:=genesis_private.curso_pessoa(); papel text; pessoa uuid:=nullif(dados->>'pessoa_id','')::uuid;
  contato uuid:=nullif(dados->>'contato_id','')::uuid; fone text:=regexp_replace(coalesce(dados->>'telefone',''),'[^0-9]','','g');
  origem text; id uuid; cmd jsonb:=jsonb_build_array(campus,dados); previa uuid; ativos int; genesiano boolean; batismo boolean; trilha boolean; v_curriculo uuid; v_cand uuid;
begin
  if eu is null or num_nonnulls(pessoa,contato)<>1 then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=nullif(dados->>'edicao_id','')::uuid and k.campus_id=campus for update;
  if e.edicao_id is null then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  batismo:=exists(select 1 from genesis_private.cursos k where k.curso_id=e.curso_id and k.componente_id=genesis_private.batismo_componente());
  trilha:=exists(select 1 from genesis_private.cursos k where k.curso_id=e.curso_id and k.componente_id=genesis_private.trilha_componente());
  papel:=genesis_private.curso_papel(e.edicao_id);
  if batismo then
    if contato is not null then raise exception 'A inscrição na Escola do Batismo exige ficha aprovada pela Secretaria' using errcode='22023'; end if;
    if pessoa=eu and genesis_private.gc_genesiano(eu,campus) then origem:='proprio';
    elsif genesis_private.secretaria_do_campus(eu,campus) then origem:='secretaria';
    else raise exception 'Inscrição indisponível' using errcode='42501'; end if;
    if not genesis_private.batismo_ficha_aprovada(pessoa,campus) then
      raise exception 'A inscrição exige ficha aprovada pela Secretaria neste campus' using errcode='22023';
    end if;
    if genesis_private.batismo_situacao(pessoa,null) in ('batizado','batizado_anterior') then
      raise exception 'Há batismo registrado para esta pessoa; não se impõe novo batismo' using errcode='22023';
    end if;
  elsif pessoa=eu and contato is null then origem:='proprio';
  elsif coalesce(papel,'') in ('lider','coordenacao') then origem:='lideranca';
  else raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  if trilha then
    if contato is not null then raise exception 'A inscrição na Trilha exige ficha aprovada pela Secretaria' using errcode='22023'; end if;
    if not genesis_private.ficha_aprovada(pessoa,campus) then
      raise exception 'A inscrição na Trilha exige ficha aprovada pela Secretaria neste campus' using errcode='22023';
    end if;
  end if;
  if contato is not null then
    select c.pessoa_id into pessoa from genesis_private.connect_contatos c where c.contato_id=contato and c.campus_id=campus and c.encerrado_em is null;
    if not found then raise exception 'Contato não encontrado neste campus' using errcode='22023'; end if;
    if pessoa is not null then contato:=null; end if;
  end if;
  genesiano:=pessoa is not null and genesis_private.gc_genesiano(pessoa,campus);
  if origem='proprio' and not genesiano then raise exception 'A inscrição própria exige vínculo genesiano ativo neste campus' using errcode='42501'; end if;
  if not genesiano and e.publico<>'externo' then raise exception 'Esta turma é exclusiva para genesianos' using errcode='22023'; end if;
  if fone='' and pessoa is not null then
    select regexp_replace(coalesce(cp.whatsapp,''),'[^0-9]','','g') into fone from genesis_private.cadastro_pessoal cp where cp.pessoa_id=pessoa;
  elsif fone='' then
    select c.telefone into fone from genesis_private.connect_contatos c where c.contato_id=contato;
  end if;
  if coalesce(fone,'') !~ '^[0-9]{8,15}$' then raise exception 'Informe um celular válido para a inscrição' using errcode='22023'; end if;
  previa:=genesis_private.iniciar('curso_inscrever',op,cmd);
  if previa is not null then return previa; end if;
  if e.situacao<>'aberta' or (e.inscricao_inicio is not null and statement_timestamp()<e.inscricao_inicio)
    or (e.inscricao_fim is not null and statement_timestamp()>e.inscricao_fim) then
    raise exception 'Inscrições fechadas para esta turma' using errcode='22023';
  end if;
  select count(*) into ativos from genesis_private.curso_inscricoes i where i.edicao_id=e.edicao_id and i.situacao='ativa';
  if ativos>=e.limite then raise exception 'Turma lotada' using errcode='22023'; end if;
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,contato_id,telefone,origem,criado_por)
    values(e.edicao_id,pessoa,contato,fone,origem,genesis_private.ator()) returning inscricao_id into id;
  if batismo and not exists(select 1 from genesis_private.batismo_candidatos k where k.situacao<>'encerrado'
      and (k.pessoa_id=pessoa or k.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=pessoa))) then
    select cu.curriculo_id into v_curriculo from genesis_private.batismo_curriculos cu where cu.curso_id=e.curso_id order by cu.versao desc limit 1;
    insert into genesis_private.batismo_candidatos(campus_id,pessoa_id,curso_id,curriculo_id,criado_por)
      values(campus,pessoa,e.curso_id,v_curriculo,genesis_private.ator()) returning candidato_id into v_cand;
    insert into genesis_private.batismo_historico(candidato_id,evento,dados,autor)
      values(v_cand,'interessado',jsonb_build_object('curriculo',v_curriculo,'origem',origem,'turma',e.edicao_id),genesis_private.ator());
  end if;
  perform genesis_private.auditar('curso_inscrever',op,cmd,'curso_inscricao',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Inscrição já registrada nesta turma' using errcode='23505';
end $$;

-- Busca de candidatos: na Trilha, só pessoas com ficha aprovada no campus (sem contatos do Connect).
create or replace function public.curso_candidatos(campus uuid, edicao uuid, busca text) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; q text:=genesis_private.busca_normalizar(btrim(coalesce(busca,''))); trilha boolean;
begin
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=edicao and k.campus_id=campus;
  if e.edicao_id is null or coalesce(genesis_private.curso_papel(edicao),'') not in ('lider','coordenacao') or char_length(q)<3 then return '[]'::jsonb; end if;
  trilha:=exists(select 1 from genesis_private.cursos k where k.curso_id=e.curso_id and k.componente_id=genesis_private.trilha_componente());
  return coalesce((select jsonb_agg(x order by x->>'nome') from (
    (select jsonb_build_object('tipo','pessoa','id',p.pessoa_id,'nome',p.nome,
        'telefone_final',right(regexp_replace(coalesce(cp.whatsapp,''),'[^0-9]','','g'),4)) x
      from public.pessoas p left join genesis_private.cadastro_pessoal cp using(pessoa_id)
      where genesis_private.busca_normalizar(p.nome) like '%'||q||'%'
        and case when trilha then genesis_private.ficha_aprovada(p.pessoa_id,campus) and (e.publico='externo' or genesis_private.gc_genesiano(p.pessoa_id,campus))
          else genesis_private.gc_genesiano(p.pessoa_id,campus) end
      limit 15)
    union all
    (select jsonb_build_object('tipo','contato','id',c.contato_id,'nome',c.nome,'telefone_final',right(c.telefone,4))
      from genesis_private.connect_contatos c
      where not trilha and e.publico='externo' and c.campus_id=campus and c.pessoa_id is null and c.encerrado_em is null and genesis_private.busca_normalizar(c.nome) like '%'||q||'%' limit 15)
  ) s),'[]'::jsonb);
end $$;

-- Painel: acrescenta mentor, pendência sem mentor e data de conclusão (vindos de trilha_situacao).
create or replace function public.trilha_painel(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.connect_pessoa(); v_lista jsonb;
begin
  if v_pessoa is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo)
    or not (genesis_private.trilha_lider(campus) or genesis_private.gabinete_pastor(campus,v_pessoa) or coalesce(genesis_private.pessoas_admin(campus),false)) then
    raise exception 'Trilha indisponível para este campus' using errcode='42501';
  end if;
  with alvo as (
    select coalesce(i.pessoa_id,c.pessoa_id) pessoa, case when coalesce(i.pessoa_id,c.pessoa_id) is null then i.contato_id end contato
    from genesis_private.curso_inscricoes i join genesis_private.curso_edicoes e on e.edicao_id=i.edicao_id
    join genesis_private.cursos k on k.curso_id=e.curso_id and k.componente_id=genesis_private.trilha_componente()
    left join genesis_private.connect_contatos c on c.contato_id=i.contato_id
    where e.campus_id=campus and i.situacao='ativa'
    union
    select c.pessoa_id, case when c.pessoa_id is null then c.contato_id end
    from genesis_private.connect_historico h join genesis_private.connect_contatos c on c.contato_id=h.contato_id
    where c.campus_id=campus and h.tipo='trilha'
    union
    select coalesce(g.pessoa_id,c.pessoa_id), case when coalesce(g.pessoa_id,c.pessoa_id) is null then g.contato_id end
    from genesis_private.gabinete_atendimentos g left join genesis_private.connect_contatos c on c.contato_id=g.contato_id
    where g.campus_id=campus
  ), linhas as (
    select a.pessoa, a.contato, coalesce(x.nome,c.nome) nome,
      coalesce((select i.telefone from genesis_private.curso_inscricoes i where (i.pessoa_id=a.pessoa or i.contato_id=a.contato) and i.telefone is not null order by i.criado_em desc limit 1),
        c.telefone,(select d.whatsapp from genesis_private.cadastro_pessoal d where d.pessoa_id=a.pessoa)) telefone,
      genesis_private.trilha_situacao(a.pessoa,a.contato,campus) s
    from alvo a left join public.pessoas x on x.pessoa_id=a.pessoa left join genesis_private.connect_contatos c on c.contato_id=a.contato
  )
  select coalesce(jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa,'contato_id',l.contato,'nome',l.nome,'telefone',l.telefone,
      'cadastro',l.pessoa is not null)||l.s order by l.nome),'[]'::jsonb) into v_lista from linhas l;
  return jsonb_build_object('pessoas',v_lista,
    'resumo',(select coalesce(jsonb_object_agg(f,n),'{}'::jsonb) from (select x->>'fase' f,count(*) n from jsonb_array_elements(v_lista) x group by 1) q),
    'sem_mentor',(select count(*) from jsonb_array_elements(v_lista) x where (x->>'sem_mentor')::boolean),
    'pastor_atual',genesis_private.gabinete_pastor(campus,v_pessoa),'pessoa',v_pessoa,
    'mentores',case when genesis_private.trilha_lider(campus) then coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',p.nome) order by p.nome)
      from public.pessoas p where genesis_private.gc_genesiano(p.pessoa_id,campus)),'[]'::jsonb) end);
end $$;

-- Minha Trilha: acrescenta a linha do tempo própria (mesma fonte do painel).
create or replace function public.trilha_minha() returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.curso_pessoa(); v_campus uuid; v_s jsonb; t genesis_private.termos_lgpd;
begin
  if v_pessoa is null then return '{}'::jsonb; end if;
  select coalesce((select g.campus_id from genesis_private.gabinete_atendimentos g where g.pessoa_id=v_pessoa),
    (select v.campus_id from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=v_pessoa order by v.inicio_em desc limit 1)) into v_campus;
  v_s:=genesis_private.trilha_situacao(v_pessoa,null,v_campus);
  select * into t from genesis_private.termos_lgpd x where x.finalidade='genesiano' and x.publicado_em is not null and x.publicado_em<=statement_timestamp()
    order by x.publicado_em desc limit 1;
  return v_s-'dispensa_gabinete'||jsonb_build_object('pode_assinar',not (v_s->>'termo')::boolean and t.termo_id is not null
      and (jsonb_array_length(v_s->'aulas')=3 or (v_s->>'excecao_trilha')::boolean),
    'termo_publicado',t.termo_id is not null,
    'termo_texto',case when t.termo_id is not null and not (v_s->>'termo')::boolean then jsonb_build_object('id',t.termo_id,'versao',t.versao,'conteudo',t.conteudo) end,
    'historico',genesis_private.trilha_linha_tempo(v_pessoa,null));
end $$;

-- Minha Jornada: data da conclusão integral e fases atuais do Batismo (apto, liberado, agendado).
create or replace function public.jornada_minha() returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.curso_pessoa(); v_campus uuid; s jsonb; b text; k uuid; l jsonb; n int;
  v_connect boolean; v_cafe boolean; v_cadastro boolean; v_gc boolean;
begin
  if v_pessoa is null then return '{}'::jsonb; end if;
  select coalesce((select g.campus_id from genesis_private.gabinete_atendimentos g where g.pessoa_id=v_pessoa),
    (select v.campus_id from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=v_pessoa order by v.inicio_em desc limit 1)) into v_campus;
  v_connect:=exists(select 1 from genesis_private.connect_contatos c where c.pessoa_id=v_pessoa);
  v_cafe:=exists(select 1 from genesis_private.pastoral_convites i join genesis_private.pastoral_cafes f using(cafe_id)
    join genesis_private.connect_contatos c on c.contato_id=i.contato_id
    where c.pessoa_id=v_pessoa and i.estado='presente' and f.cancelado_em is null);
  v_cadastro:=exists(select 1 from genesis_private.cadastro_pessoal c where c.pessoa_id=v_pessoa);
  v_gc:=exists(select 1 from genesis_private.gc_participacoes g where g.pessoa_id=v_pessoa and g.encerrada_em is null);
  s:=genesis_private.trilha_situacao(v_pessoa,null,v_campus);
  n:=jsonb_array_length(s->'aulas');
  b:=genesis_private.batismo_situacao(v_pessoa,null);
  select x.candidato_id into k from genesis_private.batismo_candidatos x where x.situacao<>'encerrado'
    and (x.pessoa_id=v_pessoa or x.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=v_pessoa))
    order by x.criado_em desc limit 1;
  if k is not null then l:=genesis_private.batismo_linha(k); end if;
  return jsonb_build_object('processo','jornada-acolhimento','ramos',jsonb_build_array(
    jsonb_build_object('nome','Acolhimento','etapas',jsonb_build_array(
      jsonb_build_object('etapa','Registro inicial no Connect','situacao',case when v_connect then 'realizada' else 'nao_aplicavel' end))),
    jsonb_build_object('nome','Café','etapas',jsonb_build_array(
      jsonb_build_object('etapa','Participação facultativa','situacao',case when v_cafe then 'realizada' else 'facultativa' end))),
    jsonb_build_object('nome','Trilha','etapas',jsonb_build_array(
      jsonb_build_object('etapa','Três aulas, em qualquer ordem','detalhe',n||' de 3','situacao',
        case when n>=3 then 'realizada' when (s->>'excecao_trilha')::boolean then 'dispensada' when n>0 then 'em_andamento' else 'nao_iniciada' end),
      jsonb_build_object('etapa','Cadastro Único','situacao',case when v_cadastro then 'realizada' else 'pendente' end),
      jsonb_build_object('etapa','Termo do Genesiano','situacao',case when (s->>'termo')::boolean then 'realizada' else 'pendente' end),
      jsonb_build_object('etapa','Gabinete Pastoral','situacao',case s#>>'{gabinete,situacao}' when 'realizado' then 'realizada'
        when 'agendado' then 'em_andamento' else 'pendente' end),
      jsonb_build_object('etapa','Conclusão integral','situacao',case when (s->>'concluida')::boolean then 'realizada' else 'pendente' end,
        'data',s->>'concluida_em'))),
    jsonb_build_object('nome','Escola do Batismo','etapas',case
      when b='batizado' then jsonb_build_array(jsonb_build_object('etapa','Batismo confirmado','situacao','realizada'))
      when b='batizado_anterior' then jsonb_build_array(jsonb_build_object('etapa','Batismo anterior reconhecido','situacao','realizada'))
      when l is null then jsonb_build_array(jsonb_build_object('etapa','Interesse e preparação','situacao','nao_iniciada'))
      else jsonb_build_array(
        jsonb_build_object('etapa','Interesse e preparação','situacao',case when l->>'fase' in ('apto','liberado','agendado') then 'realizada' else 'em_andamento' end),
        jsonb_build_object('etapa','Liberação por duas aprovações','situacao',case when l->>'fase' in ('liberado','agendado') then 'realizada'
          when l->>'fase'='apto' then 'em_andamento' else 'pendente' end),
        jsonb_build_object('etapa','Celebração agendada','situacao',case when l->>'fase'='agendado' then 'realizada' else 'pendente' end),
        jsonb_build_object('etapa','Confirmação condicionada às aulas','situacao','pendente')) end),
    jsonb_build_object('nome','GC','etapas',jsonb_build_array(
      jsonb_build_object('etapa','Participação em GC','situacao',case when v_gc then 'realizada' else 'nao_iniciada' end)))
  ));
end $$;

revoke all on function genesis_private.ficha_aprovada(uuid,uuid),genesis_private.trilha_mentor(uuid,uuid,uuid),
  genesis_private.trilha_registrar_conclusao(uuid,uuid,uuid,uuid,timestamptz),genesis_private.trilha_conclusao_gatilho(),
  genesis_private.trilha_linha_tempo(uuid,uuid) from public,anon,authenticated;
revoke all on function public.trilha_mentor_definir(uuid,uuid,uuid,uuid,uuid),public.trilha_historico(uuid,uuid,uuid) from public,anon;
grant execute on function public.trilha_mentor_definir(uuid,uuid,uuid,uuid,uuid),public.trilha_historico(uuid,uuid,uuid) to authenticated;
