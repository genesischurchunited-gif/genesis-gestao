alter table genesis_private.gcs add column endereco_autorizado boolean not null default false;
create unique index gc_vinculo_formal_unico on genesis_private.gc_participacoes(pessoa_id) where encerrada_em is null;
alter table genesis_private.gcs add column capacidade_referencia integer not null default 16 check(capacidade_referencia>0),
 add column perfil text, add column data_inicio date;

create table genesis_private.gc_supervisoes (
 id uuid primary key default gen_random_uuid(), campus_id uuid not null references public.campus(campus_id),
 nome text not null check (length(btrim(nome)) between 1 and 120), pastor uuid not null references public.pessoas(pessoa_id),
 supervisor uuid not null references public.pessoas(pessoa_id), inicio timestamptz not null default now(), fim timestamptz,
 unique(id,campus_id)
);
create table genesis_private.gc_coordenacoes (
 id uuid primary key default gen_random_uuid(), campus_id uuid not null, supervisao uuid not null,
 nome text not null check (length(btrim(nome)) between 1 and 120), coordenador uuid not null references public.pessoas(pessoa_id),
 inicio timestamptz not null default now(), fim timestamptz, unique(id,campus_id),
 foreign key(supervisao,campus_id) references genesis_private.gc_supervisoes(id,campus_id)
);
create table genesis_private.gc_estrutura_grupos (
 id uuid primary key default gen_random_uuid(), gc_id uuid not null references genesis_private.gcs(gc_id),
 coordenacao uuid not null references genesis_private.gc_coordenacoes(id), inicio timestamptz not null default now(), fim timestamptz
);
create unique index gc_coordenacao_unica on genesis_private.gc_estrutura_grupos(gc_id) where fim is null;
create table genesis_private.gc_liderancas (
 id uuid primary key default gen_random_uuid(), gc_id uuid not null references genesis_private.gcs(gc_id),
 pessoa_id uuid not null references public.pessoas(pessoa_id), inicio timestamptz not null default now(), fim timestamptz
);
create unique index gc_lider_unico on genesis_private.gc_liderancas(gc_id,pessoa_id) where fim is null;

alter table genesis_private.gc_supervisoes enable row level security;
alter table genesis_private.gc_coordenacoes enable row level security;
alter table genesis_private.gc_estrutura_grupos enable row level security;
alter table genesis_private.gc_liderancas enable row level security;
revoke all on table genesis_private.gc_supervisoes,genesis_private.gc_coordenacoes,genesis_private.gc_estrutura_grupos,genesis_private.gc_liderancas from public,anon,authenticated,service_role;

create function genesis_private.gc_genesiano(pessoa uuid,campus_alvo uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from genesis_private.vinculos_pessoa_campus v join public.campus c using(campus_id)
  where c.ativo and v.pessoa_id=pessoa and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
 and coalesce((select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h
   where h.pessoa_id=pessoa order by h.sequencia desc limit 1),'') in ('genesiano','genesiano_membro')
$$;

-- Níveis específicos do módulo. Um modo de sessão restrito não conserva atribuições operacionais.
create function genesis_private.gc_competencia(grupo uuid) returns integer
language sql stable security definer set search_path='' as $$
 select coalesce((
  select case
   when genesis_private.permite('gestao',g.campus_id) then 5
   when exists(select 1 from genesis_private.liderancas_eixo l join public.eixos a using(eixo_id)
     join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
     where a.codigo='conexao' and l.pessoa_id=u.pessoa_id and v.campus_id=g.campus_id
     and v.pessoa_id=u.pessoa_id and v.fim_em is null and v.inicio_em<=statement_timestamp()
     and l.inicio_em<=statement_timestamp() and (l.fim_em is null or l.fim_em>statement_timestamp())) then 4
   when s.pastor=u.pessoa_id then 4 when s.supervisor=u.pessoa_id then 3 when c.coordenador=u.pessoa_id then 2
   when exists(select 1 from genesis_private.gc_liderancas l where l.gc_id=g.gc_id and l.pessoa_id=u.pessoa_id and l.fim is null) then 1
   else 0 end
  from genesis_private.gcs g
  join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
  left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
  left join genesis_private.gc_coordenacoes c on c.id=e.coordenacao and c.campus_id=g.campus_id and c.fim is null
  left join genesis_private.gc_supervisoes s on s.id=c.supervisao and s.campus_id=g.campus_id and s.fim is null
  where g.gc_id=grupo and not genesis_private.modo_genesiano_ativo()
   and exists(select 1 from auth.sessions a where a.id::text=auth.jwt()->>'session_id' and a.user_id=auth.uid()
     and (a.not_after is null or a.not_after>statement_timestamp()))
   and (genesis_private.permite('gestao',g.campus_id) or genesis_private.gc_genesiano(u.pessoa_id,g.campus_id))
 ),0)
$$;

create function public.gc_estrutura_salvar(op uuid,campus_alvo uuid,acao text,dados jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare id uuid; dono uuid:=(dados->>'pessoa')::uuid; pastor_id uuid:=(dados->>'pastor')::uuid;
 grupo uuid:=(dados->>'grupo')::uuid; pai uuid:=(dados->>'pai')::uuid; cmd jsonb:=jsonb_build_array(campus_alvo,acao,dados);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Organização de GCs indisponível' using errcode='42501';
 end if;
 perform genesis_private.exigir_totp_recente();
 id:=genesis_private.iniciar('gc_estrutura_salvar',op,cmd);
 if id is not null then return id; end if;
 if acao in ('supervisao','coordenacao','lider') and
   (not genesis_private.gc_genesiano(dono,campus_alvo) or not exists(select 1 from genesis_private.cadastro_pessoal p
     where p.pessoa_id=dono and p.nascimento<=current_date-interval '18 years')) then
   raise exception 'A pessoa precisa ter 18 anos e vínculo ativo neste campus' using errcode='22023';
 end if;
 if acao in ('grupo','lider','retirar_lider') and
    not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo) then
   raise exception 'GC indisponível neste campus' using errcode='22023';
 end if;
 case acao
 when 'supervisao' then
  if not genesis_private.gc_genesiano(pastor_id,campus_alvo) then raise exception 'Pastor sem vínculo no campus' using errcode='22023'; end if;
  insert into genesis_private.gc_supervisoes(campus_id,nome,pastor,supervisor)
  values(campus_alvo,btrim(dados->>'nome'),pastor_id,dono) returning gc_supervisoes.id into id;
 when 'coordenacao' then
  insert into genesis_private.gc_coordenacoes(campus_id,supervisao,nome,coordenador)
  select campus_alvo,s.id,btrim(dados->>'nome'),dono from genesis_private.gc_supervisoes s where s.id=pai and s.campus_id=campus_alvo and s.fim is null
  returning gc_coordenacoes.id into id;
 when 'grupo' then
  if not exists(select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes s on s.id=c.supervisao
    where c.id=pai and c.campus_id=campus_alvo and c.fim is null and s.fim is null) then
   raise exception 'Coordenação indisponível' using errcode='22023';
  end if;
  update genesis_private.gc_estrutura_grupos e set fim=statement_timestamp() where e.gc_id=grupo and e.fim is null;
  insert into genesis_private.gc_estrutura_grupos(gc_id,coordenacao) values(grupo,pai) returning gc_estrutura_grupos.id into id;
 when 'lider' then
  insert into genesis_private.gc_liderancas(gc_id,pessoa_id) values(grupo,dono) returning gc_liderancas.id into id;
 when 'retirar_lider' then
  update genesis_private.gc_liderancas l set fim=statement_timestamp()
   where l.gc_id=grupo and l.pessoa_id=dono and l.fim is null returning l.id into id;
 when 'encerrar_coordenacao' then
  if exists(select 1 from genesis_private.gc_estrutura_grupos e where e.coordenacao=pai and e.fim is null) then
    raise exception 'Transfira os GCs antes de encerrar a coordenação' using errcode='22023';
  end if;
  update genesis_private.gc_coordenacoes c set fim=statement_timestamp() where c.id=pai and c.campus_id=campus_alvo and c.fim is null returning c.id into id;
 when 'encerrar_supervisao' then
  if exists(select 1 from genesis_private.gc_coordenacoes c where c.supervisao=pai and c.fim is null) then
    raise exception 'Encerre as coordenações antes de encerrar a supervisão' using errcode='22023';
  end if;
  update genesis_private.gc_supervisoes s set fim=statement_timestamp() where s.id=pai and s.campus_id=campus_alvo and s.fim is null returning s.id into id;
 else raise exception 'Ação inválida' using errcode='22023';
 end case;
 if id is null then raise exception 'Atribuição indisponível' using errcode='22023'; end if;
 perform genesis_private.auditar('gc_estrutura_salvar',op,cmd,'estrutura_gc',id,campus_alvo,null);
 return id;
end;
$$;

create function public.gc_diretorio(campus_alvo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('nome',g.nome,'bairro',g.bairro,'endereco',case when g.endereco_autorizado then g.endereco end,
   'dia',g.dia_semana,'horario',g.horario) order by g.nome),'[]'::jsonb)
 from genesis_private.gcs g join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
 where g.campus_id=campus_alvo and g.ativo and genesis_private.gc_genesiano(u.pessoa_id,campus_alvo)
$$;

create function public.gc_estrutura(campus_alvo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object('admin',genesis_private.permite('gestao',campus_alvo),
   'supervisoes',coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'nome',s.nome,'pastor',p.nome,'supervisor',q.nome))
     from genesis_private.gc_supervisoes s join public.pessoas p on p.pessoa_id=s.pastor
     join public.pessoas q on q.pessoa_id=s.supervisor
     where s.campus_id=campus_alvo and s.fim is null and (genesis_private.permite('gestao',campus_alvo) or exists(
       select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_estrutura_grupos e on e.coordenacao=c.id
       where c.supervisao=s.id and c.fim is null and e.fim is null and genesis_private.gc_competencia(e.gc_id)>0))),'[]'::jsonb),
   'coordenacoes',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'nome',c.nome,'supervisao',c.supervisao,'coordenador',p.nome))
     from genesis_private.gc_coordenacoes c join public.pessoas p on p.pessoa_id=c.coordenador
     where c.campus_id=campus_alvo and c.fim is null and (genesis_private.permite('gestao',campus_alvo) or exists(
       select 1 from genesis_private.gc_estrutura_grupos e where e.coordenacao=c.id and e.fim is null and genesis_private.gc_competencia(e.gc_id)>0))),'[]'::jsonb),
   'grupos',coalesce((select jsonb_agg(jsonb_build_object('id',g.gc_id,'nome',g.nome,'ativo',g.ativo,'coordenacao',e.coordenacao,
     'perfil',g.perfil,'endereco_autorizado',g.endereco_autorizado,'data_inicio',g.data_inicio,'capacidade',g.capacidade_referencia,
     'competencia',genesis_private.gc_competencia(g.gc_id),'vinculados',(select count(*) from genesis_private.gc_participacoes v
       where v.gc_id=g.gc_id and v.encerrada_em is null and genesis_private.gc_genesiano(v.pessoa_id,g.campus_id)),
     'lideres',coalesce((select jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome))
       from genesis_private.gc_liderancas l join public.pessoas p using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null),'[]'::jsonb))
     order by g.nome) from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
     where g.campus_id=campus_alvo and genesis_private.gc_competencia(g.gc_id)>0),'[]'::jsonb))
$$;


create function public.gc_perfil_salvar(op uuid,grupo uuid,perfil_novo text,inicio date,divulgar_endereco boolean)
returns uuid language plpgsql security definer set search_path='' as $$
declare campus uuid; id uuid; cmd jsonb:=jsonb_build_array(grupo,btrim(perfil_novo),inicio,divulgar_endereco);
begin
 if genesis_private.gc_competencia(grupo)<5 then raise exception 'Cadastro indisponível' using errcode='42501'; end if;
 if length(perfil_novo)>120 or divulgar_endereco is null then raise exception 'Dados do GC inválidos' using errcode='22023'; end if;
 id:=genesis_private.iniciar('gc_perfil_salvar',op,cmd);
 if id is not null then return id; end if;
 update genesis_private.gcs g set perfil=nullif(btrim(perfil_novo),''),data_inicio=inicio,endereco_autorizado=divulgar_endereco
 where g.gc_id=grupo returning g.campus_id into campus;
 perform genesis_private.auditar('gc_perfil_salvar',op,cmd,'gc',grupo,campus,null);
 return grupo;
end;
$$;

create table genesis_private.gc_programacoes (
 id uuid primary key default gen_random_uuid(), gc_id uuid not null references genesis_private.gcs(gc_id),
 dia smallint not null, hora time not null, ativo boolean not null, inicio timestamptz not null, fim timestamptz
);
create unique index gc_programacao_vigente on genesis_private.gc_programacoes(gc_id) where fim is null;
alter table genesis_private.gc_programacoes enable row level security;
revoke all on table genesis_private.gc_programacoes from public,anon,authenticated,service_role;
insert into genesis_private.gc_programacoes(gc_id,dia,hora,ativo,inicio)
 select gc_id,dia_semana,horario,ativo,criado_em from genesis_private.gcs;

create function genesis_private.gc_versionar_programacao() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if tg_op='UPDATE' and row(old.dia_semana,old.horario,old.ativo) is not distinct from row(new.dia_semana,new.horario,new.ativo) then return new; end if;
 if tg_op='UPDATE' then
  update genesis_private.gc_programacoes p set fim=statement_timestamp() where p.gc_id=new.gc_id and p.fim is null;
 end if;
 insert into genesis_private.gc_programacoes(gc_id,dia,hora,ativo,inicio)
 values(new.gc_id,new.dia_semana,new.horario,new.ativo,case when tg_op='INSERT' then new.criado_em else statement_timestamp() end);
 return new;
end;
$$;
create trigger versionar_programacao after insert or update on genesis_private.gcs
 for each row execute function genesis_private.gc_versionar_programacao();

alter table genesis_private.gc_encontros_registros add column situacao text not null default 'realizado'
 check(situacao in ('realizado','nao_realizado','reagendado')),
 add column motivo text, add column novo_horario timestamp,
 alter column tema drop not null;
alter table genesis_private.gc_encontros_registros add constraint gc_resultado_coerente check(
 (situacao='realizado' and tema is not null) or
 (situacao='nao_realizado' and nullif(btrim(motivo),'') is not null and visitantes=0) or
 (situacao='reagendado' and novo_horario is not null and visitantes=0)
);
create table genesis_private.gc_frequencias (
 encontro_id uuid not null references genesis_private.gc_encontros_registros(encontro_id),
 pessoa_id uuid not null references public.pessoas(pessoa_id),
 situacao text not null check(situacao in ('presente','ausente','justificada','visitante')),
 autor uuid not null references genesis_private.usuarios(usuario_id), atualizada_em timestamptz not null default now(),
 primary key(encontro_id,pessoa_id)
);
alter table genesis_private.gc_frequencias enable row level security;
revoke all on table genesis_private.gc_frequencias from public,anon,authenticated,service_role;

create function genesis_private.gc_slots(grupo uuid,de date,ate date)
returns table(id uuid,dia date,inicio timestamp,inicio_utc timestamptz,situacao text,tema text,visitantes integer,motivo text,novo_horario timestamp)
language sql stable security definer set search_path='' as $$
 with previstos as (
   select distinct on (d.data) d.data dia,d.data+p.hora inicio_local
   from genesis_private.gcs g join public.campus c using(campus_id)
   join genesis_private.gc_programacoes p on p.gc_id=g.gc_id
   cross join lateral (select n::date data from generate_series(de::timestamp,ate::timestamp,'1 day') n) d
   where g.gc_id=grupo and p.ativo and p.dia=extract(dow from d.data) and ate-de between 0 and 93
   and ((d.data+p.hora) at time zone c.fuso_iana)>=p.inicio
   and (p.fim is null or ((d.data+p.hora) at time zone c.fuso_iana)<p.fim)
   order by d.data,p.inicio desc
 ), base as (
   select p.dia,p.inicio_local from previstos p
   union all
   select e.dia,e.dia + g.horario from genesis_private.gc_encontros_registros e
   join genesis_private.gcs g using(gc_id) where e.gc_id=grupo and e.dia between de and ate
   and not exists(select 1 from previstos p where p.dia=e.dia)
 )
 select md5('gcs:'||grupo||':'||b.dia)::uuid,b.dia,b.inicio_local,
   coalesce(e.novo_horario,b.inicio_local) at time zone c.fuso_iana,
   coalesce(e.situacao,case when (b.inicio_local at time zone c.fuso_iana)<statement_timestamp() then 'sem_registro' else 'previsto' end),
   e.tema,e.visitantes,e.motivo,e.novo_horario
 from base b join genesis_private.gcs g on g.gc_id=grupo join public.campus c using(campus_id)
 left join genesis_private.gc_encontros_registros e on e.gc_id=grupo and e.encontro_id=md5('gcs:'||grupo||':'||b.dia)::uuid
 order by b.dia
$$;

create function public.gc_encontros(grupo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Encontros indisponíveis' using errcode='42501'; end if;
 if de is null or ate is null or ate-de not between 0 and 93 then raise exception 'Período inválido' using errcode='22023'; end if;
 return coalesce((select jsonb_agg(to_jsonb(x)) from genesis_private.gc_slots(grupo,de,ate) x),'[]'::jsonb);
end;
$$;

create function public.gc_resultado_salvar(op uuid,grupo uuid,dia date,estado text,dados jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare registro uuid; x record; campus uuid; fuso text; novo timestamp; cmd jsonb:=jsonb_build_array(grupo,dia,estado,dados);
begin
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Registro indisponível' using errcode='42501'; end if;
 registro:=genesis_private.iniciar('gc_resultado_salvar',op,cmd);
 if registro is not null then return registro; end if;
 perform 1 from genesis_private.gcs g where g.gc_id=grupo for update;
 select * into x from genesis_private.gc_slots(grupo,dia,dia);
 if not found or estado is null or estado not in ('realizado','nao_realizado','reagendado') or
   x.situacao in ('realizado','nao_realizado') or (estado<>'reagendado' and x.inicio_utc>statement_timestamp()) then
   raise exception 'Encontro indisponível para esta operação' using errcode='22023';
 end if;
 select g.campus_id,c.fuso_iana into strict campus,fuso from genesis_private.gcs g join public.campus c using(campus_id) where g.gc_id=grupo;
 novo:=(dados->>'novo_horario')::timestamp;
 if estado='reagendado' and (novo is null or (novo at time zone fuso)<=statement_timestamp()
   or ((novo at time zone fuso) at time zone fuso)<>novo) then
   raise exception 'Informe um novo horário futuro no fuso do campus' using errcode='22023';
 end if;
 insert into genesis_private.gc_encontros_registros(encontro_id,gc_id,dia,tema,visitantes,autor,situacao,motivo,novo_horario)
 values(x.id,grupo,dia,case when estado='realizado' then nullif(btrim(dados->>'tema'),'') end,
   case when estado='realizado' then coalesce((dados->>'visitantes')::int,0) else 0 end,
   genesis_private.ator(),estado,nullif(btrim(dados->>'motivo'),''),case when estado='reagendado' then novo else x.novo_horario end)
 on conflict(encontro_id) do update set situacao=excluded.situacao,tema=excluded.tema,visitantes=excluded.visitantes,
 motivo=excluded.motivo,novo_horario=excluded.novo_horario,autor=excluded.autor;
 perform genesis_private.auditar('gc_resultado_salvar',op,cmd,'encontro_gc',x.id,campus,null);
 return x.id;
end;
$$;

create or replace function public.gc_registrar_encontro(op uuid,campus_alvo uuid,grupo uuid,dia date,tema text,visitantes integer)
returns uuid language plpgsql security definer set search_path=''
as $$
begin
 if not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo) then
   raise exception 'GC indisponível' using errcode='42501';
 end if;
 return public.gc_resultado_salvar(op,grupo,dia,'realizado',jsonb_build_object('tema',tema,'visitantes',visitantes));
end;
$$;

create function public.gc_frequencia_salvar(op uuid,encontro uuid,pessoa uuid,estado text)
returns uuid language plpgsql security definer set search_path='' as $$
declare grupo uuid; campus uuid; dia_encontro date; id uuid; cmd jsonb:=jsonb_build_array(encontro,pessoa,estado);
begin
 select e.gc_id,g.campus_id,e.dia into grupo,campus,dia_encontro from genesis_private.gc_encontros_registros e
 join genesis_private.gcs g using(gc_id) where e.encontro_id=encontro and e.situacao='realizado';
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Frequência indisponível' using errcode='42501'; end if;
 id:=genesis_private.iniciar('gc_frequencia_salvar',op,cmd); if id is not null then return id; end if;
 if not genesis_private.gc_genesiano(pessoa,campus) or estado is null or estado not in ('presente','ausente','justificada','visitante')
  or ((estado<>'visitante') <> exists(select 1 from genesis_private.gc_participacoes v where v.gc_id=grupo and v.pessoa_id=pessoa
     and v.iniciada_em::date<=dia_encontro and (v.encerrada_em is null or v.encerrada_em::date>=dia_encontro))) then
   raise exception 'A frequência precisa corresponder ao vínculo ou à condição de visitante' using errcode='22023';
 end if;
 insert into genesis_private.gc_frequencias(encontro_id,pessoa_id,situacao,autor)
 values(encontro,pessoa,estado,genesis_private.ator())
 on conflict(encontro_id,pessoa_id) do update set situacao=excluded.situacao,autor=excluded.autor,atualizada_em=statement_timestamp();
 perform genesis_private.auditar('gc_frequencia_salvar',op,cmd,'encontro_gc',encontro,campus,null);
 return encontro;
end;
$$;

create function public.gc_frequencia(encontro uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('pessoa',p.pessoa_id,'nome',p.nome,'situacao',f.situacao) order by p.nome),'[]'::jsonb)
 from genesis_private.gc_frequencias f join public.pessoas p using(pessoa_id)
 join genesis_private.gc_encontros_registros e using(encontro_id)
 where f.encontro_id=encontro and genesis_private.gc_competencia(e.gc_id)>0
$$;

create function public.gc_participantes_escopo(grupo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',v.participacao_id,'pessoa',p.pessoa_id,'nome',p.nome) order by p.nome),'[]'::jsonb)
 from genesis_private.gc_participacoes v join public.pessoas p using(pessoa_id)
 join genesis_private.gcs g using(gc_id)
 where g.gc_id=grupo and genesis_private.gc_competencia(grupo)>0 and v.encerrada_em is null
  and genesis_private.gc_genesiano(v.pessoa_id,g.campus_id)
$$;

create function public.gc_pendencias(campus_alvo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if de is null or ate is null or ate-de not between 0 and 93 then raise exception 'Período inválido' using errcode='22023'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',g.gc_id,'nome',g.nome,'coordenacao',e.coordenacao,
   'lideres',coalesce((select string_agg(p.nome,', ' order by p.nome) from genesis_private.gc_liderancas l
    join public.pessoas p using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null),''),
   'previstos',x.previstos,'realizados',x.realizados,'nao_realizados',x.nao_realizados,'sem_registro',x.sem_registro,
   'reagendados',x.reagendados,'visitantes',x.visitantes,
   'prolongado',g.ativo and coalesce((select max(r.dia) from genesis_private.gc_encontros_registros r where r.gc_id=g.gc_id and r.situacao='realizado'),g.criado_em::date)<=current_date-30)
   order by g.nome)
  from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
  cross join lateral (select count(*) previstos,count(*) filter(where s.situacao='realizado') realizados,
    count(*) filter(where s.situacao='nao_realizado') nao_realizados,
    count(*) filter(where s.situacao='sem_registro' or (s.situacao='reagendado' and s.inicio_utc<statement_timestamp())) sem_registro,
    count(*) filter(where s.situacao='reagendado') reagendados,
    coalesce(sum(s.visitantes) filter(where s.situacao='realizado'),0) visitantes
    from genesis_private.gc_slots(g.gc_id,de,ate) s) x
  where g.campus_id=campus_alvo and genesis_private.gc_competencia(g.gc_id)>0),'[]'::jsonb);
end;
$$;

create or replace function public.agenda_consultar(campus_alvo uuid, de date, ate date) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare igreja public.campus%rowtype; gerir boolean;
begin
  if not genesis_private.pode_consultar_mapa(campus_alvo) then
    raise exception 'Agenda indisponível para este campus' using errcode='42501';
  end if;
  if de is null or ate is null or ate<de or ate-de>70 then
    raise exception 'Período inválido para consulta da agenda' using errcode='22023';
  end if;
  select * into strict igreja from public.campus c where c.campus_id=campus_alvo;
  gerir:=genesis_private.pode_gerir_agenda(campus_alvo);
  return jsonb_build_object('campus',igreja.nome,'fuso',igreja.fuso_iana,
    'hoje',(statement_timestamp() at time zone igreja.fuso_iana)::date,'gerir',gerir,
    'tipos',coalesce((select jsonb_agg(jsonb_build_object('id',t.tipo_id,'nome',t.nome,'ativo',t.ativo,
       'celebracao',t.referencia='celebracao','disponivel',t.ativo and t.referencia is distinct from 'atendimento') order by t.nome)
       from genesis_private.agenda_tipos t where t.campus_id=campus_alvo and gerir),'[]'::jsonb),
    'ocorrencias',coalesce((
      with dias as (
        select d::date as data from generate_series(de::timestamp,ate::timestamp,interval '1 day') d
      ), candidato as (
        select d.data as dia, a.atividade_id::text as origem, 'agenda'::text as fonte, a.titulo, t.nome as tipo,
          a.descricao,a.modalidade,case when r.cancelada then 'cancelada' else a.estado end as estado,a.fuso,
          coalesce(r.inicio_local,d.data + a.inicio_local::time) as inicio,
          coalesce(r.fim_local,d.data + a.inicio_local::time + (a.fim_local-a.inicio_local)) as fim,
          coalesce(r.revisao,0) as versao, a.visibilidade
        from genesis_private.agenda_atividades a
        join genesis_private.agenda_tipos t using (tipo_id,campus_id)
        cross join lateral (
          select data from dias
          union select alteracao.data_original from genesis_private.agenda_revisoes_ocorrencia alteracao
            where alteracao.atividade_id=a.atividade_id
              and alteracao.inicio_local>=de::timestamp and alteracao.inicio_local<(ate+1)::timestamp
        ) d
        left join lateral (
          select * from genesis_private.agenda_revisoes_ocorrencia r
          where r.atividade_id=a.atividade_id and r.data_original=d.data order by r.revisao desc limit 1
        ) r on true
        cross join lateral (select genesis_private.agenda_indice(a.inicio_local::date,d.data,a.frequencia,a.intervalo) as i) indice
        where a.campus_id=campus_alvo
          and (gerir or (a.visibilidade='campus' and a.estado in ('planejada','confirmada','realizada','cancelada')))
          and indice.i is not null and (a.limite_dia is null or d.data<=a.limite_dia)
          and genesis_private.agenda_no_limite(a.inicio_local::date,d.data,a.frequencia,indice.i,a.limite_quantidade)
        union all
        select d.data,t.tipo_id::text,'igrejas',coalesce(especial.nome,t.nome),'Celebrações','','presencial','planejada',
          igreja.fuso_iana,d.data+t.horario,null::timestamp,0,'campus'
        from genesis_private.tipos_culto t cross join dias d
        left join lateral (
          select e.nome from genesis_private.agenda_celebracoes_especiais e
          where e.tipo_culto_id=t.tipo_id and e.dia=d.data order by e.revisao desc limit 1
        ) especial on true
        where t.campus_id=campus_alvo and t.ativo and t.horario is not null
          and t.dia_semana=extract(dow from d.data)

      )
      select jsonb_agg(jsonb_build_object(
        'id',md5(x.fonte||':'||x.origem||':'||x.dia::text)::uuid,'fonte',x.fonte,'titulo',x.titulo,
        'edicao',case when gerir and x.fonte='agenda' then jsonb_build_object(
          'atividade',x.origem,'data_original',x.dia,'versao',x.versao) end,
        'visibilidade',x.visibilidade,'tipo',x.tipo,'descricao',x.descricao,'modalidade',x.modalidade,'estado',x.estado,
        'inicio_local',x.inicio,'fim_local',x.fim,'inicio_utc',x.inicio at time zone x.fuso,
        'fim_utc',x.fim at time zone x.fuso
      ) order by x.inicio,x.titulo,x.origem)
      from candidato x
      where x.inicio::date between de and ate
        and (x.inicio at time zone x.fuso) at time zone x.fuso=x.inicio
        and (x.fim is null or (x.fim at time zone x.fuso) at time zone x.fuso=x.fim)
    ),'[]'::jsonb));
end;
$$;


create table genesis_private.gc_multiplicacoes (
 id uuid primary key default gen_random_uuid(), origem uuid not null references genesis_private.gcs(gc_id),
 dados jsonb not null, autor uuid not null references genesis_private.usuarios(usuario_id),
 situacao text not null check(situacao in ('planejada','efetivada')),
 criada_em timestamptz not null default statement_timestamp(), efetivada_em timestamptz,
 efetivada_por uuid references genesis_private.usuarios(usuario_id)
);
create table genesis_private.gc_origens (
 destino uuid primary key references genesis_private.gcs(gc_id), origem uuid not null references genesis_private.gcs(gc_id),
 multiplicacao uuid not null references genesis_private.gc_multiplicacoes(id), check(destino<>origem)
);
create table genesis_private.gc_notificacoes (
 multiplicacao uuid not null references genesis_private.gc_multiplicacoes(id), pessoa_id uuid not null references public.pessoas(pessoa_id),
 origem uuid not null references genesis_private.gcs(gc_id), destino uuid not null references genesis_private.gcs(gc_id),
 criada_em timestamptz not null default statement_timestamp(), lida_em timestamptz, primary key(multiplicacao,pessoa_id)
);
alter table genesis_private.gc_multiplicacoes enable row level security;
alter table genesis_private.gc_origens enable row level security;
alter table genesis_private.gc_notificacoes enable row level security;
revoke all on table genesis_private.gc_multiplicacoes,genesis_private.gc_origens,genesis_private.gc_notificacoes from public,anon,authenticated,service_role;

create function public.gc_multiplicacao_planejar(op uuid,grupo uuid,distribuicao jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare id uuid; campus uuid; cmd jsonb:=jsonb_build_array(grupo,distribuicao);
begin
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Planejamento indisponível' using errcode='42501'; end if;
 if jsonb_typeof(distribuicao) is distinct from 'array' or jsonb_array_length(distribuicao) not between 1 and 500 then
  raise exception 'Informe a distribuição proposta' using errcode='22023';
 end if;
 id:=genesis_private.iniciar('gc_multiplicacao_planejar',op,cmd); if id is not null then return id; end if;
 select g.campus_id into strict campus from genesis_private.gcs g where g.gc_id=grupo;
 insert into genesis_private.gc_multiplicacoes(origem,dados,autor,situacao) values(grupo,distribuicao,genesis_private.ator(),'planejada')
 returning gc_multiplicacoes.id into id;
 perform genesis_private.auditar('gc_multiplicacao_planejar',op,cmd,'multiplicacao_gc',id,campus,null);
 return id;
end;
$$;

create function public.gc_multiplicacao_efetivar(op uuid,plano uuid)
returns uuid language plpgsql security definer set search_path='' as $$
declare m genesis_private.gc_multiplicacoes%rowtype; mov jsonb; origem_v genesis_private.gc_participacoes%rowtype;
 alvo uuid; campus uuid; id uuid; cmd jsonb:=jsonb_build_array(plano);
begin
 select * into m from genesis_private.gc_multiplicacoes p where p.id=plano;
 if genesis_private.gc_competencia(m.origem)<2 then raise exception 'Efetivação indisponível' using errcode='42501'; end if;
 id:=genesis_private.iniciar('gc_multiplicacao_efetivar',op,cmd); if id is not null then return id; end if;
 select * into m from genesis_private.gc_multiplicacoes p where p.id=plano for update;
 if m.situacao<>'planejada' then raise exception 'Plano já efetivado' using errcode='22023'; end if;
 select g.campus_id into strict campus from genesis_private.gcs g where g.gc_id=m.origem;
 perform 1 from public.campus c where c.campus_id=campus for update;
 if (select count(distinct x->>'participacao') from jsonb_array_elements(m.dados) x)<>jsonb_array_length(m.dados) then
   raise exception 'Há participações repetidas ou inválidas no plano' using errcode='22023';
 end if;
 for mov in select value from jsonb_array_elements(m.dados) loop
   alvo:=(mov->>'destino')::uuid;
   select * into origem_v from genesis_private.gc_participacoes v
    where v.participacao_id=(mov->>'participacao')::uuid and v.gc_id=m.origem and v.encerrada_em is null for update;
   if not found or not genesis_private.gc_genesiano(origem_v.pessoa_id,campus) or alvo=m.origem
     or not exists(select 1 from genesis_private.gcs g where g.gc_id=alvo and g.campus_id=campus and g.ativo)
     or genesis_private.gc_competencia(alvo)<2
     or exists(select 1 from genesis_private.gc_origens o where o.destino=alvo and o.origem<>m.origem)
     or exists(with recursive ancestrais(gc) as (
        select m.origem union select z.origem from genesis_private.gc_origens z join ancestrais a on a.gc=z.destino
      ) select 1 from ancestrais where gc=alvo) then
     raise exception 'Participante ou destino fora da distribuição autorizada' using errcode='22023';
   end if;
   insert into genesis_private.gc_origens(destino,origem,multiplicacao) values(alvo,m.origem,plano) on conflict(destino) do nothing;
   update genesis_private.gc_participacoes v set encerrada_em=statement_timestamp(),motivo_encerramento='Multiplicação aprovada'
    where v.participacao_id=origem_v.participacao_id;
   insert into genesis_private.gc_participacoes(gc_id,pessoa_id,principal,concordancia,registrada_por)
   values(alvo,origem_v.pessoa_id,true,'Transferência por multiplicação institucional '||plano,genesis_private.ator());
   insert into genesis_private.gc_notificacoes(multiplicacao,pessoa_id,origem,destino)
   values(plano,origem_v.pessoa_id,m.origem,alvo);
 end loop;
 update genesis_private.gc_multiplicacoes p set situacao='efetivada',efetivada_em=statement_timestamp(),efetivada_por=genesis_private.ator() where p.id=plano;
 perform genesis_private.auditar('gc_multiplicacao_efetivar',op,cmd,'multiplicacao_gc',plano,campus,null);
 return plano;
end;
$$;

create function public.gc_multiplicacoes(grupo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'situacao',m.situacao,'data',m.criada_em,'quantidade',jsonb_array_length(m.dados))
   order by m.criada_em desc),'[]'::jsonb)
 from genesis_private.gc_multiplicacoes m where m.origem=grupo and genesis_private.gc_competencia(grupo)>0
$$;
create function public.gc_meus_avisos() returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',n.multiplicacao,'origem',a.nome,'destino',b.nome,'data',n.criada_em)
  order by n.criada_em desc),'[]'::jsonb)
 from genesis_private.gc_notificacoes n join genesis_private.gcs a on a.gc_id=n.origem join genesis_private.gcs b on b.gc_id=n.destino
 join genesis_private.usuarios u on u.pessoa_id=n.pessoa_id where u.usuario_id=genesis_private.ator()
   and n.lida_em is null and genesis_private.gc_genesiano(u.pessoa_id,b.campus_id)
$$;
create function public.gc_marcar_aviso(plano uuid) returns void
language sql security definer set search_path='' as $$
 update genesis_private.gc_notificacoes n set lida_em=statement_timestamp() from genesis_private.usuarios u
 where n.multiplicacao=plano and n.pessoa_id=u.pessoa_id and u.usuario_id=genesis_private.ator() and n.lida_em is null
$$;

do $grants$
declare f record;
begin
 for f in select n.nspname as esquema,p.proname,p.oid from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where (n.nspname='genesis_private' and p.proname in ('gc_genesiano','gc_competencia','gc_versionar_programacao','gc_slots'))
   or (n.nspname='public' and p.proname in ('gc_estrutura_salvar','gc_diretorio','gc_estrutura','gc_perfil_salvar','gc_encontros',
    'gc_resultado_salvar','gc_frequencia_salvar','gc_frequencia','gc_participantes_escopo','gc_pendencias',
    'gc_multiplicacao_planejar','gc_multiplicacao_efetivar','gc_multiplicacoes','gc_meus_avisos','gc_marcar_aviso'))
 loop
  execute format('revoke all on function %I.%I(%s) from public,anon,authenticated,service_role',f.esquema,f.proname,pg_get_function_identity_arguments(f.oid));
  if f.esquema='public' then
   execute format('grant execute on function %I.%I(%s) to authenticated',f.esquema,f.proname,pg_get_function_identity_arguments(f.oid));
  end if;
 end loop;
end;
$grants$;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,
 versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('gc-hierarquia','Gestão de GCs','Supervisões, coordenações, grupos e lideranças compartilhadas com escopo por atribuição.','Estrutura e competências de GCs','0.5.0-rc.8','0.5.0-rc.9','A designar',date '2026-12-02'),
 ('vinculo-gc','Gestão de GCs','Vínculo único, visitas e transferência por multiplicação aprovada com aviso ao participante.','Fluxos de vinculação e multiplicação','0.5.0-rc.8','0.5.0-rc.9','A designar',date '2026-12-02'),
 ('agenda-gc','Agenda institucional','Programação semanal e frequência consultadas exclusivamente na área dos GCs.','Fluxo de encontros e pendências','0.5.0-rc.8','0.5.0-rc.9','A designar',date '2026-12-02');

create table genesis_private.gc_resultados_historico (
 id uuid primary key default gen_random_uuid(), encontro uuid not null references genesis_private.gc_encontros_registros(encontro_id),
 anterior jsonb not null, alterado_em timestamptz not null default statement_timestamp()
);
alter table genesis_private.gc_resultados_historico enable row level security;
revoke all on table genesis_private.gc_resultados_historico from public,anon,authenticated,service_role;
create function genesis_private.gc_guardar_resultado() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 insert into genesis_private.gc_resultados_historico(encontro,anterior) values(old.encontro_id,to_jsonb(old));
 return new;
end;
$$;
revoke all on function genesis_private.gc_guardar_resultado() from public,anon,authenticated,service_role;
create trigger gc_guardar_resultado before update on genesis_private.gc_encontros_registros for each row execute function genesis_private.gc_guardar_resultado();

create function public.gc_multiplicacao_detalhar(plano uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare m genesis_private.gc_multiplicacoes%rowtype; resultado jsonb;
begin
 select * into m from genesis_private.gc_multiplicacoes a where a.id=plano;
 if genesis_private.gc_competencia(m.origem)<2 then raise exception 'Plano indisponível' using errcode='42501'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('nome',p.nome,'destino',d.nome) order by p.nome),'[]'::jsonb)
 into resultado from jsonb_array_elements(m.dados) x
 join genesis_private.gc_participacoes v on v.participacao_id=(x->>'participacao')::uuid and v.gc_id=m.origem
 join public.pessoas p on p.pessoa_id=v.pessoa_id
 join genesis_private.gcs d on d.gc_id=(x->>'destino')::uuid and genesis_private.gc_competencia(d.gc_id)>=2;
 if jsonb_array_length(resultado)<>jsonb_array_length(m.dados) then
   raise exception 'A distribuição contém um destino fora da sua competência ou um vínculo inválido' using errcode='42501';
 end if;
 return resultado;
end;
$$;

create function public.gc_mapa_estrutura(campus_alvo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('gc',g.nome,'coordenacao',c.nome,'supervisao',s.nome,
   'pastor',p.nome,'coordenador',q.nome,'supervisor',r.nome,'lideres',(select string_agg(lp.nome,', ' order by lp.nome)
    from genesis_private.gc_liderancas l join public.pessoas lp using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null)) order by g.nome),'[]'::jsonb)
 from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
 left join genesis_private.gc_coordenacoes c on c.id=e.coordenacao and c.campus_id=g.campus_id and c.fim is null
 left join genesis_private.gc_supervisoes s on s.id=c.supervisao and s.fim is null
 left join public.pessoas p on p.pessoa_id=s.pastor
 left join public.pessoas q on q.pessoa_id=c.coordenador
 left join public.pessoas r on r.pessoa_id=s.supervisor
 where g.campus_id=campus_alvo and g.ativo and genesis_private.pode_consultar_mapa(campus_alvo)
$$;

create function public.gc_buscar_visitante(grupo uuid,nome_completo text) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome)),'[]'::jsonb)
 from public.pessoas p join genesis_private.gcs g on g.gc_id=grupo
 where genesis_private.gc_competencia(grupo)>0 and length(btrim(nome_completo)) between 4 and 200
 and lower(p.nome)=lower(btrim(nome_completo)) and genesis_private.gc_genesiano(p.pessoa_id,g.campus_id)
$$;

revoke all on function public.gc_multiplicacao_detalhar(uuid),public.gc_mapa_estrutura(uuid),public.gc_buscar_visitante(uuid,text)
 from public,anon,authenticated,service_role;
grant execute on function public.gc_multiplicacao_detalhar(uuid),public.gc_mapa_estrutura(uuid),public.gc_buscar_visitante(uuid,text) to authenticated;

create or replace function public.gc_vincular(op uuid,campus_alvo uuid,grupo uuid,pessoa uuid,principal boolean,concordancia text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare registro uuid; cmd jsonb:=jsonb_build_array(campus_alvo,grupo,pessoa,principal,btrim(concordancia));
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Gestão de participantes indisponível' using errcode='42501';
 end if;
 registro:=genesis_private.iniciar('gc_vincular',op,cmd);
 if registro is not null then return registro; end if;
 if principal is distinct from true then
   raise exception 'Visitas são registradas na frequência do encontro. O vínculo formal é único.' using errcode='22023';
 end if;
 if not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo and g.ativo)
  or not exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=pessoa
    and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
  or coalesce((select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h
    where h.pessoa_id=pessoa order by h.sequencia desc limit 1),'') not in ('genesiano','genesiano_membro') then
   raise exception 'GC ou Genesiano indisponível neste campus' using errcode='22023';
 end if;
 insert into genesis_private.gc_participacoes(gc_id,pessoa_id,principal,concordancia,registrada_por)
 values(grupo,pessoa,principal,btrim(concordancia),genesis_private.ator()) returning participacao_id into registro;
 perform genesis_private.auditar('gc_vincular',op,cmd,'gc_participacao',registro,campus_alvo,null);
 return registro;
end;
$$;
