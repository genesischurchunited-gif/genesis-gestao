-- DIR-BATISMO-DIVULGACAO-FINAL-20261209 · Divulgação da turma da Escola do Batismo (A15-18/19/21), somente avisos internos.
-- Decisões do Diretor: (1) destinatário menor recebe a comunicação somente pelos responsáveis legais cadastrados, nunca diretamente;
-- (2) remarcação ou cancelamento da turma sempre gera novo aviso aos inscritos, com a mesma regra para menores, preservando histórico
-- e sem duplicar a publicação; (3) a divulgação padrão informa data, horário, campus, local detalhado e nome do ministrante.
-- Público da divulgação (proposta delimitada pela Arquitetura): Genesianos com ficha aprovada no campus e situação conhecida
-- "não batizado" (batismo anterior e situação desconhecida ficam fora) e pastores do campus. Sem inscrição automática,
-- sem disparo externo, sem demanda automática de Comunicação e sem competência nova: divulga só a liderança do Batismo no campus.
-- Idade desconhecida não recebe aviso direto (evita comunicação direta a menor); fica contada como "sem canal".

create table genesis_private.batismo_turma_avisos(
  aviso_id uuid primary key default gen_random_uuid(),
  edicao_id uuid not null references genesis_private.curso_edicoes(edicao_id),
  campus_id uuid not null references public.campus(campus_id),
  tipo text not null check (tipo in ('divulgacao','remarcacao','cancelamento')),
  conteudo jsonb not null,
  destinatarios integer not null default 0,
  sem_canal integer not null default 0,
  autor uuid references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default statement_timestamp()
);
create unique index batismo_turma_divulgacao_unica on genesis_private.batismo_turma_avisos(edicao_id) where tipo='divulgacao';
create index on genesis_private.batismo_turma_avisos(edicao_id,registrado_em desc);
alter table genesis_private.batismo_turma_avisos enable row level security;
revoke all on genesis_private.batismo_turma_avisos from public,anon,authenticated;

alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check check (tipo in ('contribuicao_alterada','zeladoria_estoque_minimo',
  'zeladoria_baixa','zeladoria_inventario','zeladoria_emprestimo','zeladoria_manutencao','zeladoria_ambiente','zeladoria_limpeza_ausencias','batismo','batismo_turma'));

-- Turma da Escola do Batismo (curso do componente batismo).
create function genesis_private.batismo_turma(p_edicao uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select exists(select 1 from genesis_private.curso_edicoes e join genesis_private.cursos k using(curso_id)
    where e.edicao_id=p_edicao and k.componente_id=genesis_private.batismo_componente())
$$;

-- Conteúdo padrão: primeira aula ativa programada (data, horário, local detalhado), campus e ministrante
-- (professor da primeira aula; sem professor, coordenação da turma). "faltando" lista o que impede divulgar.
create function genesis_private.batismo_turma_conteudo(p_edicao uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; v_curso text; v_campus text; v_aula uuid; v_ini timestamp; v_fim timestamp; v_local text; v_min text;
  v_falta text[]:='{}'; v_texto text;
begin
  select * into e from genesis_private.curso_edicoes x where x.edicao_id=p_edicao;
  if e.edicao_id is null then return null; end if;
  select k.titulo into v_curso from genesis_private.cursos k where k.curso_id=e.curso_id;
  select c.nome into v_campus from public.campus c where c.campus_id=e.campus_id;
  select au.aula_id, a.inicio_local, a.fim_local, nullif(btrim(au.local),'') into v_aula, v_ini, v_fim, v_local
  from genesis_private.curso_aulas au join genesis_private.agenda_atividades a on a.atividade_id=au.atividade_id
  where au.edicao_id=p_edicao and au.removida_em is null and a.estado<>'cancelada'
  order by a.inicio_local, au.ordem limit 1;
  select x.nome into v_min from genesis_private.curso_atuacoes t join public.pessoas x using(pessoa_id)
  where t.edicao_id=p_edicao and t.removido_em is null and ((t.aula_id=v_aula and t.funcao='professor') or (t.aula_id is null and t.funcao='coordenador'))
  order by (t.funcao='professor') desc, t.designado_em limit 1;
  if v_ini is null then v_falta:=v_falta||'data e horário da primeira aula'; end if;
  if v_local is null then v_falta:=v_falta||'local detalhado da primeira aula'; end if;
  if v_min is null then v_falta:=v_falta||'ministrante (professor da primeira aula ou coordenação)'; end if;
  v_texto:=v_curso||' · '||e.identificacao||' · Campus '||v_campus
    ||' · '||coalesce(to_char(v_ini,'DD/MM/YYYY')||' às '||to_char(v_ini,'HH24:MI'),'data a definir')
    ||' · Local: '||coalesce(v_local,'a definir')||' · Ministrante: '||coalesce(v_min,'a definir');
  return jsonb_build_object('curso',v_curso,'turma',e.identificacao,'campus',v_campus,'inicio',v_ini,'fim',v_fim,
    'data',to_char(v_ini,'DD/MM/YYYY'),'horario',to_char(v_ini,'HH24:MI'),'local',v_local,'ministrante',v_min,
    'situacao',e.situacao,'faltando',to_jsonb(v_falta),'texto',v_texto);
end $$;

-- Destinatário do aviso para uma pessoa: maior de idade recebe; menor só pelo responsável legal cadastrado; idade desconhecida não recebe.
create function genesis_private.batismo_destinatario(p_pessoa uuid) returns uuid
language sql stable security definer set search_path to '' as $$
  select case when d.nascimento is null then null
    when d.nascimento>current_date-interval '18 years' then d.responsavel_pessoa_id
    else d.pessoa_id end
  from genesis_private.cadastro_pessoal d where d.pessoa_id=p_pessoa
$$;

-- Público de cada aviso (pessoa de origem e destinatário efetivo; destinatário nulo = sem canal interno).
create function genesis_private.batismo_turma_alvos(p_edicao uuid, p_tipo text) returns table(pessoa uuid, destino uuid)
language sql stable security definer set search_path to '' as $$
  with e as (select x.edicao_id, x.campus_id from genesis_private.curso_edicoes x where x.edicao_id=p_edicao)
  select v.pessoa_id, genesis_private.batismo_destinatario(v.pessoa_id)
  from (select distinct v.pessoa_id from genesis_private.vinculos_pessoa_campus v, e
        where p_tipo='divulgacao' and v.campus_id=e.campus_id and v.fim_em is null and v.inicio_em<=statement_timestamp()) v, e
  where genesis_private.ficha_aprovada(v.pessoa_id,e.campus_id) and genesis_private.batismo_situacao(v.pessoa_id,null)='nao_batizado'
  union all
  select distinct p.pessoa_id, p.pessoa_id from genesis_private.pastoral_equipe p, e
  where p_tipo='divulgacao' and p.campus_id=e.campus_id and p.papel='pastor' and p.fim_em is null and p.inicio_em<=statement_timestamp()
  union all
  select coalesce(i.pessoa_id,c.pessoa_id), case when coalesce(i.pessoa_id,c.pessoa_id) is not null
      then genesis_private.batismo_destinatario(coalesce(i.pessoa_id,c.pessoa_id)) end
  from genesis_private.curso_inscricoes i left join genesis_private.connect_contatos c on c.contato_id=i.contato_id
  where p_tipo<>'divulgacao' and i.edicao_id=p_edicao and i.situacao='ativa'
$$;

-- Registra o aviso, gera os alertas internos (um por destinatário) e devolve o aviso. Não envia nada para fora do sistema.
create function genesis_private.batismo_turma_avisar(p_edicao uuid, p_tipo text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare v_campus uuid; v_cont jsonb; v_aviso uuid; v_autor uuid:=genesis_private.ator(); v_eu uuid; v_rotulo text; v_dest integer; v_sem integer;
begin
  select x.campus_id into v_campus from genesis_private.curso_edicoes x where x.edicao_id=p_edicao;
  v_cont:=genesis_private.batismo_turma_conteudo(p_edicao);
  select u.pessoa_id into v_eu from genesis_private.usuarios u where u.usuario_id=v_autor;
  v_rotulo:=case p_tipo when 'divulgacao' then 'Nova turma' when 'remarcacao' then 'Turma remarcada' else 'Turma cancelada' end;
  select count(distinct a.destino) filter (where a.destino is not null and a.destino is distinct from v_eu), count(*) filter (where a.destino is null)
    into v_dest, v_sem from genesis_private.batismo_turma_alvos(p_edicao,p_tipo) a;
  insert into genesis_private.batismo_turma_avisos(edicao_id,campus_id,tipo,conteudo,destinatarios,sem_canal,autor)
    values(p_edicao,v_campus,p_tipo,v_cont,v_dest,v_sem,v_autor) returning aviso_id into v_aviso;
  insert into genesis_private.alertas_internos(campus_id,pessoa_id,tipo,titulo,dados)
  select v_campus, d.destino, 'batismo_turma',
    left('Escola do Batismo · '||v_rotulo||' · '||coalesce(v_cont->>'data','data a definir')||coalesce(' '||(v_cont->>'horario'),'')||' · '||(v_cont->>'campus'),160),
    jsonb_build_object('aviso',v_aviso,'edicao',p_edicao,'tipo',p_tipo,'texto',v_rotulo||': '||(v_cont->>'texto'))
  from (select distinct a.destino from genesis_private.batismo_turma_alvos(p_edicao,p_tipo) a where a.destino is not null and a.destino is distinct from v_eu) d;
  return v_aviso;
end $$;

-- Divulgação: só liderança do Batismo no campus; publicação única por turma; conteúdo padrão completo.
create function public.batismo_turma_divulgar(op uuid, campus uuid, edicao uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,edicao); v_previa uuid; e genesis_private.curso_edicoes; v_cont jsonb; v_aviso uuid;
begin
  select * into e from genesis_private.curso_edicoes x where x.edicao_id=edicao and x.campus_id=campus for update;
  if e.edicao_id is null or not genesis_private.batismo_turma(edicao) or genesis_private.connect_pessoa() is null
    or not coalesce(genesis_private.batismo_lider(campus),false) then raise exception 'Divulgação indisponível' using errcode='42501'; end if;
  v_previa:=genesis_private.iniciar('batismo_turma_divulgar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if e.situacao in ('cancelada','concluida') then raise exception 'Turma encerrada não pode ser divulgada' using errcode='22023'; end if;
  if exists(select 1 from genesis_private.batismo_turma_avisos a where a.edicao_id=edicao and a.tipo='divulgacao') then
    raise exception 'Turma já divulgada; alterações relevantes geram aviso próprio' using errcode='23505';
  end if;
  v_cont:=genesis_private.batismo_turma_conteudo(edicao);
  if jsonb_array_length(v_cont->'faltando')>0 then
    raise exception 'Complete antes de divulgar: %',(select string_agg(f,', ') from jsonb_array_elements_text(v_cont->'faltando') f) using errcode='22023';
  end if;
  v_aviso:=genesis_private.batismo_turma_avisar(edicao,'divulgacao');
  perform genesis_private.auditar('batismo_turma_divulgar',op,cmd,'batismo_turma_aviso',v_aviso,campus,null);
  return v_aviso;
end $$;

-- Reaviso automático: cancelamento da turma.
create function genesis_private.batismo_turma_cancelada() returns trigger
language plpgsql security definer set search_path to '' as $$
begin
  if new.situacao='cancelada' and old.situacao<>'cancelada' and genesis_private.batismo_turma(new.edicao_id) then
    perform genesis_private.batismo_turma_avisar(new.edicao_id,'cancelamento');
  end if;
  return null;
end $$;
create trigger batismo_turma_cancelada after update of situacao on genesis_private.curso_edicoes
  for each row execute function genesis_private.batismo_turma_cancelada();

-- Reaviso automático: remarcação de data/horário de aula ativa de turma não encerrada. Um aviso por turma e transação.
create function genesis_private.batismo_turma_remarcada(p_atividade uuid) returns void
language plpgsql security definer set search_path to '' as $$
declare v_edicao uuid;
begin
  select au.edicao_id into v_edicao from genesis_private.curso_aulas au join genesis_private.curso_edicoes e using(edicao_id)
  where au.atividade_id=p_atividade and au.removida_em is null and e.situacao not in ('cancelada','concluida');
  if v_edicao is null or not genesis_private.batismo_turma(v_edicao) then return; end if;
  if exists(select 1 from genesis_private.batismo_turma_avisos a where a.edicao_id=v_edicao and a.tipo='remarcacao' and a.registrado_em>=transaction_timestamp()) then return; end if;
  perform genesis_private.batismo_turma_avisar(v_edicao,'remarcacao');
end $$;

create function genesis_private.batismo_atividade_remarcada() returns trigger
language plpgsql security definer set search_path to '' as $$
begin
  if (new.inicio_local,new.fim_local) is distinct from (old.inicio_local,old.fim_local) then
    perform genesis_private.batismo_turma_remarcada(new.atividade_id);
  end if;
  return null;
end $$;
create trigger batismo_atividade_remarcada after update of inicio_local,fim_local on genesis_private.agenda_atividades
  for each row execute function genesis_private.batismo_atividade_remarcada();

create function genesis_private.batismo_ocorrencia_remarcada() returns trigger
language plpgsql security definer set search_path to '' as $$
begin
  perform genesis_private.batismo_turma_remarcada(new.atividade_id);
  return null;
end $$;
create trigger batismo_ocorrencia_remarcada after insert on genesis_private.agenda_revisoes_ocorrencia
  for each row execute function genesis_private.batismo_ocorrencia_remarcada();

-- Avisos da Escola do Batismo recebidos pela própria pessoa (Meus cursos). Só os alertas do próprio destinatário.
create function public.batismo_avisos_meus() returns jsonb
language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id',a.alerta_id,'titulo',a.titulo,'texto',a.dados->>'texto','tipo',a.dados->>'tipo',
      'criado_em',a.criado_em,'lido',a.lido_em is not null) order by a.criado_em desc),'[]'::jsonb)
  from (select * from genesis_private.alertas_internos x where x.tipo='batismo_turma' and genesis_private.curso_pessoa() is not null
        and x.pessoa_id=genesis_private.curso_pessoa() and (x.lido_em is null or x.criado_em>statement_timestamp()-interval '60 days')
        order by x.criado_em desc limit 20) a
$$;

-- Contexto da Escola: turma ganha conteúdo de divulgação e avisos (apenas para a liderança).
create or replace function public.batismo_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.connect_pessoa(); v_lider boolean; v_admin boolean; v_papeis text[];
begin
  if v_pessoa is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then return '{}'::jsonb; end if;
  v_lider:=genesis_private.batismo_lider(campus);
  v_admin:=coalesce(genesis_private.pessoas_admin(campus),false);
  v_papeis:=genesis_private.batismo_papeis_aprovacao(campus);
  if not (v_lider or v_admin or cardinality(v_papeis)>0) then return '{}'::jsonb; end if;
  return jsonb_build_object('papel',case when v_lider then 'lider' when v_admin then 'admin' else 'aprovador' end,'lider',v_lider,'admin',v_admin,'pessoa',v_pessoa,
    'secretaria','secretaria'=any(v_papeis),'aprovacao',to_jsonb(v_papeis),
    'cursos',coalesce((select jsonb_agg(jsonb_build_object('curso_id',k.curso_id,'titulo',k.titulo,
        'curriculos',(select coalesce(jsonb_agg(jsonb_build_object('curriculo_id',cu.curriculo_id,'versao',cu.versao,'aulas',cardinality(cu.chaves),'chaves',to_jsonb(cu.chaves),
            'definido_em',cu.definido_em) order by cu.versao desc),'[]'::jsonb) from genesis_private.batismo_curriculos cu where cu.curso_id=k.curso_id),
        'turmas',(select coalesce(jsonb_agg(jsonb_build_object('edicao_id',e.edicao_id,'identificacao',e.identificacao,'situacao',e.situacao,
            'aulas',(select coalesce(jsonb_agg(jsonb_build_object('aula_id',au.aula_id,'ordem',au.ordem,'titulo',au.titulo,'chave',au.chave) order by au.ordem),'[]'::jsonb)
              from genesis_private.curso_aulas au where au.edicao_id=e.edicao_id and au.removida_em is null))
            ||case when v_lider then jsonb_build_object('divulgacao',genesis_private.batismo_turma_conteudo(e.edicao_id),
              'avisos',(select coalesce(jsonb_agg(jsonb_build_object('tipo',a.tipo,'em',a.registrado_em,'destinatarios',a.destinatarios,'sem_canal',a.sem_canal) order by a.registrado_em desc),'[]'::jsonb)
                from genesis_private.batismo_turma_avisos a where a.edicao_id=e.edicao_id)) else '{}'::jsonb end
            order by e.criado_em desc),'[]'::jsonb)
          from genesis_private.curso_edicoes e where e.curso_id=k.curso_id and e.campus_id=campus)) order by k.titulo)
      from genesis_private.cursos k where k.componente_id=genesis_private.batismo_componente() and k.ativo),'[]'::jsonb),
    'celebracoes',coalesce((select jsonb_agg(jsonb_build_object('celebracao_id',ce.celebracao_id,'inicio',ce.inicio_local,'fim',ce.fim_local,'local',ce.local,
        'situacao',ce.situacao,'versao',ce.versao,'candidatos',(select count(*) from genesis_private.batismo_candidatos k where k.celebracao_id=ce.celebracao_id),
        'pastores',(select coalesce(jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',x.nome) order by x.nome),'[]'::jsonb)
          from genesis_private.batismo_celebracao_pastores p join public.pessoas x using(pessoa_id) where p.celebracao_id=ce.celebracao_id)) order by ce.inicio_local desc)
      from genesis_private.batismo_celebracoes ce where ce.campus_id=campus and (ce.situacao='agendada' or ce.inicio_local>=(statement_timestamp()-interval '90 days')::timestamp)),'[]'::jsonb),
    'pastores',coalesce((select jsonb_agg(distinct jsonb_build_object('pessoa_id',e.pessoa_id,'nome',x.nome))
      from genesis_private.pastoral_equipe e join public.pessoas x using(pessoa_id) where e.campus_id=campus and e.papel='pastor' and e.fim_em is null),'[]'::jsonb));
end $$;

revoke all on function genesis_private.batismo_turma(uuid),genesis_private.batismo_turma_conteudo(uuid),genesis_private.batismo_destinatario(uuid),genesis_private.batismo_turma_alvos(uuid,text),
  genesis_private.batismo_turma_avisar(uuid,text),genesis_private.batismo_turma_cancelada(),genesis_private.batismo_turma_remarcada(uuid),
  genesis_private.batismo_atividade_remarcada(),genesis_private.batismo_ocorrencia_remarcada() from public,anon,authenticated;
revoke all on function public.batismo_turma_divulgar(uuid,uuid,uuid),public.batismo_avisos_meus() from public,anon;
grant execute on function public.batismo_turma_divulgar(uuid,uuid,uuid),public.batismo_avisos_meus() to authenticated;
