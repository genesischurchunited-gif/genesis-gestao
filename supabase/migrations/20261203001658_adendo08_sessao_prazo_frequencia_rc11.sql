create table genesis_private.sessoes_modo_gestao (
 sessao_id uuid primary key references auth.sessions(id) on delete cascade,
 ativada_em timestamptz not null default statement_timestamp()
);
alter table genesis_private.sessoes_modo_gestao enable row level security;
revoke all on genesis_private.sessoes_modo_gestao from public,anon,authenticated,service_role;

create or replace function genesis_private.sessao_elegivel_para_modo() returns uuid
language sql stable security definer set search_path='' as $$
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
   )
$$;

create or replace function genesis_private.modo_genesiano_ativo() returns boolean
language sql stable security definer set search_path='' as $$
 select not exists(select 1 from genesis_private.sessoes_modo_gestao m
   where m.sessao_id=genesis_private.sessao_elegivel_para_modo())
$$;

create or replace function public.alternar_modo_sessao(op uuid,genesiano boolean) returns jsonb
language plpgsql security definer set search_path='' as $$
declare sessao uuid:=genesis_private.sessao_elegivel_para_modo(); cmd jsonb;
begin
 if sessao is null or genesiano is null then
   raise exception 'Alternância indisponível para esta sessão' using errcode='42501';
 end if;
 perform 1 from auth.sessions s where s.id=sessao for update;
 if genesis_private.sessao_elegivel_para_modo() is distinct from sessao then
   raise exception 'Alternância indisponível para esta sessão' using errcode='42501';
 end if;
 cmd:=jsonb_build_array(sessao,genesiano);
 if genesis_private.iniciar('alternar_modo_sessao',op,cmd) is not null then return public.contexto_modo_sessao(); end if;
 if genesiano then
   delete from genesis_private.sessoes_modo_gestao m where m.sessao_id=sessao;
 else
   insert into genesis_private.sessoes_modo_gestao(sessao_id) values(sessao) on conflict do nothing;
 end if;
 perform genesis_private.auditar('alternar_modo_sessao',op,cmd,'sessao',sessao,null,null);
 return public.contexto_modo_sessao();
end;
$$;

create function genesis_private.gc_frequencia_incompleta(grupo uuid,encontro uuid,dia_original date) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from genesis_private.gc_participacoes v
   join genesis_private.gcs g on g.gc_id=v.gc_id join public.campus c on c.campus_id=g.campus_id
   where v.gc_id=grupo and (v.iniciada_em at time zone c.fuso_iana)::date<=dia_original
     and (v.encerrada_em is null or (v.encerrada_em at time zone c.fuso_iana)::date>=dia_original)
     and not exists(select 1 from genesis_private.gc_frequencias f where f.encontro_id=encontro
       and f.pessoa_id=v.pessoa_id and f.situacao in ('presente','ausente','justificada')))
$$;

create function genesis_private.gc_lancamento_pendente(grupo uuid,encontro uuid,dia_original date,
  inicio timestamptz,situacao text) returns boolean
language sql stable security definer set search_path='' as $$
 select inicio+interval '24 hours'<=statement_timestamp()
   and (situacao in ('sem_registro','reagendado') or
     (situacao='realizado' and genesis_private.gc_frequencia_incompleta(grupo,encontro,dia_original)))
$$;

revoke all on function genesis_private.gc_frequencia_incompleta(uuid,uuid,date),
 genesis_private.gc_lancamento_pendente(uuid,uuid,date,timestamptz,text)
 from public,anon,authenticated,service_role;

create or replace function public.gc_meus_lembretes() returns jsonb
language sql stable security definer set search_path='' as $$
 with lideranca as (
   select g.gc_id,g.nome,g.campus_id,l.inicio,
     (statement_timestamp() at time zone c.fuso_iana)::date hoje,
     (l.inicio at time zone c.fuso_iana)::date inicio_local
   from genesis_private.usuarios u join genesis_private.gc_liderancas l using(pessoa_id)
   join genesis_private.gcs g using(gc_id) join public.campus c using(campus_id)
   where u.usuario_id=genesis_private.ator() and l.fim is null and l.inicio<=statement_timestamp()
   and genesis_private.gc_competencia(g.gc_id)>0
 ), pendencias as (
   select l.nome,l.campus_id,x.dia,x.inicio_utc,x.id,l.gc_id,
     (select jsonb_build_object('data',c.criada_em,'mensagem',c.mensagem)
      from genesis_private.gc_cobrancas c where c.gc_id=l.gc_id and c.dia=x.dia
      order by c.criada_em desc,c.id desc limit 1) cobranca
   from lideranca l
   cross join lateral generate_series(0,greatest(0,(l.hoje-l.inicio_local)/90)) periodos(n)
   cross join lateral genesis_private.gc_slots(l.gc_id,l.inicio_local+90*periodos.n,
     least(l.hoje,l.inicio_local+90*periodos.n+89)) x
   where genesis_private.gc_lancamento_pendente(l.gc_id,x.id,x.dia,x.inicio_utc,x.situacao)
 )
 select coalesce(jsonb_agg(to_jsonb(p) order by p.inicio_utc desc),'[]'::jsonb) from pendencias p
$$;

create or replace function public.gc_cobrar_encontro(op uuid,grupo uuid,dia_previsto date,mensagem text) returns uuid
language plpgsql security definer set search_path='' as $$
declare id uuid; campus uuid; comando jsonb:=jsonb_build_array(grupo,dia_previsto,nullif(btrim(mensagem),''));
begin
 if genesis_private.gc_competencia(grupo)<2 then
   raise exception 'Cobrança indisponível para este grupo' using errcode='42501';
 end if;
 id:=genesis_private.iniciar('gc_cobrar_encontro',op,comando);
 if id is not null then return id; end if;
 select g.campus_id into strict campus from genesis_private.gcs g where g.gc_id=grupo for update;
 if not exists(select 1 from genesis_private.gc_slots(grupo,dia_previsto,dia_previsto) s
   where genesis_private.gc_lancamento_pendente(grupo,s.id,s.dia,s.inicio_utc,s.situacao)) then
   raise exception 'O encontro não tem lançamento pendente' using errcode='22023';
 end if;
 insert into genesis_private.gc_cobrancas(gc_id,dia,autor,mensagem)
 values(grupo,dia_previsto,genesis_private.ator(),nullif(btrim(mensagem),'')) returning gc_cobrancas.id into id;
 perform genesis_private.auditar('gc_cobrar_encontro',op,comando,'gc_cobranca',id,campus,null);
 return id;
end;
$$;

create function genesis_private.gc_resumo_frequencia(encontro uuid,data_encontro date) returns jsonb
language sql stable security definer set search_path='' as $$
 with presencas as (
  select extract(year from age(data_encontro,p.nascimento))::int idade
   from genesis_private.gc_frequencias f
   left join genesis_private.cadastro_pessoal p on p.pessoa_id=f.pessoa_id and p.nascimento<=data_encontro
   where f.encontro_id=encontro and f.situacao='presente'
 )
 select jsonb_build_object(
  'principal',count(*) filter(where idade>=12),
  'adolescentes',count(*) filter(where idade between 12 and 16),
  'criancas',count(*) filter(where idade<=11),
  'sem_idade',count(*) filter(where idade is null),
  'total',count(*)) from presencas
$$;
revoke all on function genesis_private.gc_resumo_frequencia(uuid,date) from public,anon,authenticated,service_role;

create or replace function public.gc_encontros(grupo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Encontros indisponíveis' using errcode='42501'; end if;
 if de is null or ate is null or ate-de not between 0 and 93 then raise exception 'Período inválido' using errcode='22023'; end if;
 return coalesce((select jsonb_agg(to_jsonb(x)||jsonb_build_object('prazo',x.inicio_utc+interval '24 hours',
   'pendente',genesis_private.gc_lancamento_pendente(grupo,x.id,x.dia,x.inicio_utc,x.situacao),
   'frequencia',case when x.situacao='realizado' then genesis_private.gc_resumo_frequencia(x.id,
     coalesce(x.novo_horario::date,x.dia)) end)) from genesis_private.gc_slots(grupo,de,ate) x),'[]'::jsonb);
end;
$$;

create or replace function public.gc_pendencias(campus_alvo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if de is null or ate is null or ate-de not between 0 and 93 then raise exception 'Período inválido' using errcode='22023'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',g.gc_id,'nome',g.nome,'coordenacao',e.coordenacao,
   'lideres',coalesce((select string_agg(p.nome,', ' order by p.nome) from genesis_private.gc_liderancas l
    join public.pessoas p using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null),''),
   'previstos',x.previstos,'realizados',x.realizados,'nao_realizados',x.nao_realizados,'sem_registro',x.sem_registro,'pendentes',x.pendentes,
   'reagendados',x.reagendados,'visitantes',x.visitantes,
   'prolongado',g.ativo and coalesce((select max(r.dia) from genesis_private.gc_encontros_registros r where r.gc_id=g.gc_id and r.situacao='realizado'),g.criado_em::date)<=current_date-30)
   order by g.nome)
  from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
  cross join lateral (select count(*) previstos,count(*) filter(where s.situacao='realizado') realizados,
    count(*) filter(where s.situacao='nao_realizado') nao_realizados,
    count(*) filter(where s.situacao='sem_registro' or (s.situacao='reagendado' and s.inicio_utc<statement_timestamp())) sem_registro,

    count(*) filter(where genesis_private.gc_lancamento_pendente(g.gc_id,s.id,s.dia,s.inicio_utc,s.situacao)) pendentes,
    count(*) filter(where s.situacao='reagendado') reagendados,
    coalesce(sum(s.visitantes) filter(where s.situacao='realizado'),0) visitantes
    from genesis_private.gc_slots(g.gc_id,de,ate) s) x
  where g.campus_id=campus_alvo and genesis_private.gc_competencia(g.gc_id)>0),'[]'::jsonb);
end;
$$;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('sessao-inicial','Usuários e Permissões','Sessões novas operam em Modo Genesiano até ativação explícita da Gestão.','Modo Genesiano','0.5.0-rc.10','0.5.0-rc.11','A designar',date '2026-12-02'),
 ('prazo-gc','Gestão de GCs','Cobrança e pendência após 24 horas do horário previsto para realização e frequência.','Fluxo de encontros e pendências','0.5.0-rc.10','0.5.0-rc.11','A designar',date '2026-12-02');

create or replace function public.gc_frequencia(encontro uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 with dados as (
   select e.*,c.fuso_iana from genesis_private.gc_encontros_registros e
   join genesis_private.gcs g using(gc_id) join public.campus c using(campus_id)
   where e.encontro_id=encontro and e.situacao='realizado' and genesis_private.gc_competencia(e.gc_id)>0
 ), pessoas as (
   select f.pessoa_id,f.situacao from dados e join genesis_private.gc_frequencias f using(encontro_id)
   union all
   select distinct v.pessoa_id,'pendente' from dados e join genesis_private.gc_participacoes v using(gc_id)
    where (v.iniciada_em at time zone e.fuso_iana)::date<=e.dia
    and (v.encerrada_em is null or (v.encerrada_em at time zone e.fuso_iana)::date>=e.dia)
    and not exists(select 1 from genesis_private.gc_frequencias f where f.encontro_id=e.encontro_id and f.pessoa_id=v.pessoa_id)
 )
 select coalesce(jsonb_agg(jsonb_build_object('pessoa',p.pessoa_id,'nome',p.nome,'situacao',f.situacao) order by p.nome),'[]'::jsonb)
 from pessoas f join public.pessoas p using(pessoa_id)
$$;

create or replace function public.gc_frequencia_salvar(op uuid,encontro uuid,pessoa uuid,estado text)
returns uuid language plpgsql security definer set search_path='' as $$
declare grupo uuid; campus uuid; dia_encontro date; fuso text; id uuid; cmd jsonb:=jsonb_build_array(encontro,pessoa,estado);
begin
 select e.gc_id,g.campus_id,e.dia,c.fuso_iana into grupo,campus,dia_encontro,fuso from genesis_private.gc_encontros_registros e
 join genesis_private.gcs g using(gc_id) join public.campus c using(campus_id) where e.encontro_id=encontro and e.situacao='realizado';
 if genesis_private.gc_competencia(grupo)<1 then raise exception 'Frequência indisponível' using errcode='42501'; end if;
 id:=genesis_private.iniciar('gc_frequencia_salvar',op,cmd); if id is not null then return id; end if;
 if not genesis_private.gc_genesiano(pessoa,campus) or estado is null or estado not in ('presente','ausente','justificada','visitante')
  or ((estado<>'visitante') <> exists(select 1 from genesis_private.gc_participacoes v where v.gc_id=grupo and v.pessoa_id=pessoa
     and (v.iniciada_em at time zone fuso)::date<=dia_encontro and (v.encerrada_em is null or (v.encerrada_em at time zone fuso)::date>=dia_encontro))) then
   raise exception 'A frequência precisa corresponder ao vínculo ou à condição de visitante' using errcode='22023';
 end if;
 insert into genesis_private.gc_frequencias(encontro_id,pessoa_id,situacao,autor)
 values(encontro,pessoa,estado,genesis_private.ator())
 on conflict(encontro_id,pessoa_id) do update set situacao=excluded.situacao,autor=excluded.autor,atualizada_em=statement_timestamp();
 perform genesis_private.auditar('gc_frequencia_salvar',op,cmd,'encontro_gc',encontro,campus,null);
 return encontro;
end;
$$;

create or replace function public.gc_estrutura(campus_alvo uuid) returns jsonb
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
     'capacidade_contagem',(select count(*) from genesis_private.gc_participacoes v
       join genesis_private.cadastro_pessoal p using(pessoa_id)
       join public.campus c on c.campus_id=g.campus_id
       where v.gc_id=g.gc_id and v.encerrada_em is null and genesis_private.gc_genesiano(v.pessoa_id,g.campus_id)
       and p.nascimento<=((statement_timestamp() at time zone c.fuso_iana)::date-interval '12 years')::date),
     'competencia',genesis_private.gc_competencia(g.gc_id),'vinculados',(select count(*) from genesis_private.gc_participacoes v
       where v.gc_id=g.gc_id and v.encerrada_em is null and genesis_private.gc_genesiano(v.pessoa_id,g.campus_id)),
     'lideres',coalesce((select jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome))
       from genesis_private.gc_liderancas l join public.pessoas p using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null),'[]'::jsonb))
     order by g.nome) from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
     where g.campus_id=campus_alvo and genesis_private.gc_competencia(g.gc_id)>0),'[]'::jsonb))
$$;
