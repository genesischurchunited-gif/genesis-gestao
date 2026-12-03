create table genesis_private.gc_visitas (
 encontro uuid not null references genesis_private.gc_encontros_registros(encontro_id),
 pessoa uuid not null references public.pessoas(pessoa_id),
 campus_origem uuid not null references public.campus(campus_id),
 gc_origem uuid references genesis_private.gcs(gc_id),
 criado_em timestamptz not null default statement_timestamp(),
 primary key(encontro,pessoa)
);
create table genesis_private.gc_avisos_visita (
 encontro uuid not null,
 pessoa uuid not null,
 destinatario uuid not null references public.pessoas(pessoa_id),
 primary key(encontro,pessoa,destinatario),
 foreign key(encontro,pessoa) references genesis_private.gc_visitas(encontro,pessoa)
);
create index gc_avisos_visita_destinatario on genesis_private.gc_avisos_visita(destinatario);
create index gc_visitas_pessoa on genesis_private.gc_visitas(pessoa,criado_em desc);
alter table genesis_private.gc_visitas enable row level security;
alter table genesis_private.gc_avisos_visita enable row level security;
revoke all on genesis_private.gc_visitas,genesis_private.gc_avisos_visita from public,anon,authenticated,service_role;

create function public.gc_origens_visita(grupo uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',c.campus_id,'nome',c.nome) order by c.nome),'[]'::jsonb)
 from public.campus c where c.ativo and genesis_private.gc_competencia(grupo)>0
$$;

create function public.gc_localizar_visitante(grupo uuid,campus_origem uuid,nome_completo text) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome)),'[]'::jsonb)
 from public.pessoas p
 join genesis_private.vinculos_pessoa_campus v using(pessoa_id)
 where v.campus_id=campus_origem and v.fim_em is null and v.inicio_em<=statement_timestamp()
   and genesis_private.gc_competencia(grupo)>0 and length(btrim(nome_completo)) between 4 and 200
   and lower(p.nome)=lower(btrim(nome_completo)) and genesis_private.gc_genesiano(p.pessoa_id,campus_origem)
$$;

create function public.gc_registrar_visita(op uuid,encontro uuid,pessoa uuid,campus_origem uuid) returns uuid
language plpgsql security definer set search_path='' as $$
declare grupo_visitado uuid; campus_visitado uuid; grupo_origem uuid; dia date; fuso text; id uuid;
 comando jsonb:=jsonb_build_array(encontro,pessoa,campus_origem);
begin
 select e.gc_id,g.campus_id,e.dia,c.fuso_iana into grupo_visitado,campus_visitado,dia,fuso
 from genesis_private.gc_encontros_registros e join genesis_private.gcs g using(gc_id)
 join public.campus c using(campus_id)
 where e.encontro_id=encontro and e.situacao='realizado' for update of e;
 if genesis_private.gc_competencia(grupo_visitado)<1 then
   raise exception 'Registro de visita indisponível' using errcode='42501';
 end if;
 id:=genesis_private.iniciar('gc_registrar_visita',op,comando);
 if id is not null then return id; end if;
 if campus_origem is null or not genesis_private.gc_genesiano(pessoa,campus_origem)
  or exists(select 1 from genesis_private.gc_participacoes v
    where v.gc_id=grupo_visitado and v.pessoa_id=pessoa
    and (v.iniciada_em at time zone fuso)::date<=dia and
    (v.encerrada_em is null or (v.encerrada_em at time zone fuso)::date>=dia))
  or exists(select 1 from genesis_private.gc_frequencias f where f.encontro_id=encontro and f.pessoa_id=pessoa
    and f.situacao<>'visitante') then
   raise exception 'Genesiano indisponível para visita. Confira sua congregação e o vínculo no encontro.' using errcode='22023';
 end if;
 select g.gc_id into grupo_origem from genesis_private.gc_participacoes v join genesis_private.gcs g using(gc_id)
 where v.pessoa_id=pessoa and v.encerrada_em is null and g.campus_id=campus_origem and g.gc_id<>grupo_visitado;
 insert into genesis_private.gc_visitas(encontro,pessoa,campus_origem,gc_origem)
 values(encontro,pessoa,campus_origem,grupo_origem) on conflict on constraint gc_visitas_pkey do nothing;
 if found then
   insert into genesis_private.gc_frequencias(encontro_id,pessoa_id,situacao,autor)
   values(encontro,pessoa,'visitante',genesis_private.ator()) on conflict(encontro_id,pessoa_id) do nothing;
   insert into genesis_private.gc_avisos_visita(encontro,pessoa,destinatario)
   select encontro,pessoa,r.destinatario from (
    select l.pessoa_id destinatario from genesis_private.gc_liderancas l
      where l.gc_id=grupo_origem and l.inicio<=statement_timestamp() and l.fim is null
    union
    select c.coordenador from genesis_private.gc_estrutura_grupos a
      join genesis_private.gc_coordenacoes c on c.id=a.coordenacao
      where a.gc_id=grupo_origem and a.fim is null and c.fim is null
    union
    select s.pastor from genesis_private.gc_supervisoes s
      where campus_origem<>campus_visitado and s.campus_id=campus_origem and s.fim is null
   ) r where genesis_private.gc_genesiano(r.destinatario,campus_origem);
 end if;
 perform genesis_private.auditar('gc_registrar_visita',op,comando,'encontro_gc',encontro,campus_visitado,campus_origem);
 return encontro;
end;
$$;

create function public.gc_avisos_visitas(pessoal boolean default false) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('dia',coalesce(e.novo_horario::date,e.dia),
   'pessoa',p.nome,'gc_origem',o.nome,'gc_visitado',g.nome,'campus_origem',v.campus_origem,
   'congregacao_visitada',c.nome) order by e.dia desc),'[]'::jsonb)
 from (
   select v.* from genesis_private.gc_visitas v join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
   where pessoal and v.pessoa=u.pessoa_id
   union all
   select v.* from genesis_private.gc_avisos_visita a
   join genesis_private.gc_visitas v using(encontro,pessoa)
   join genesis_private.usuarios u on u.pessoa_id=a.destinatario and u.usuario_id=genesis_private.ator()
   where not pessoal and not genesis_private.modo_genesiano_ativo()
     and genesis_private.gc_genesiano(u.pessoa_id,v.campus_origem)
     and (exists(select 1 from genesis_private.gc_liderancas l
        where l.gc_id=v.gc_origem and l.pessoa_id=u.pessoa_id and l.inicio<=statement_timestamp() and l.fim is null)
       or exists(select 1 from genesis_private.gc_estrutura_grupos h join genesis_private.gc_coordenacoes q on q.id=h.coordenacao
        where h.gc_id=v.gc_origem and h.fim is null and q.fim is null and q.coordenador=u.pessoa_id)
       or exists(select 1 from genesis_private.gc_supervisoes s join genesis_private.gc_encontros_registros y on y.encontro_id=v.encontro
        join genesis_private.gcs dest on dest.gc_id=y.gc_id where dest.campus_id<>v.campus_origem
        and s.campus_id=v.campus_origem and s.pastor=u.pessoa_id and s.fim is null))
 ) v join genesis_private.gc_encontros_registros e on e.encontro_id=v.encontro
 join genesis_private.gcs g on g.gc_id=e.gc_id join public.campus c on c.campus_id=g.campus_id
 join public.pessoas p on p.pessoa_id=v.pessoa left join genesis_private.gcs o on o.gc_id=v.gc_origem
 where e.situacao='realizado'
$$;

revoke all on function public.gc_origens_visita(uuid),public.gc_localizar_visitante(uuid,uuid,text),
 public.gc_registrar_visita(uuid,uuid,uuid,uuid),public.gc_avisos_visitas(boolean) from public,anon,authenticated,service_role;
grant execute on function public.gc_origens_visita(uuid),public.gc_localizar_visitante(uuid,uuid,text),
 public.gc_registrar_visita(uuid,uuid,uuid,uuid),public.gc_avisos_visitas(boolean) to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values('visitas-entre-congregacoes','Gestão de GCs','Registro de visitas nominais de Genesianos com origem, histórico e avisos internos deduplicados.',
 'Fluxo de visitas e notificações','0.5.0-rc.12','0.5.0-rc.13','A designar',date '2026-12-02');

create function public.gc_alertas_ausencias() returns jsonb
language sql stable security definer set search_path='' as $$
 with grupos as (
  select g.gc_id,g.nome,g.campus_id,c.fuso_iana from genesis_private.gcs g join public.campus c using(campus_id)
  join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
  where genesis_private.gc_competencia(g.gc_id)>0 and
   (exists(select 1 from genesis_private.gc_liderancas l
      where l.gc_id=g.gc_id and l.pessoa_id=u.pessoa_id and l.inicio<=statement_timestamp() and l.fim is null)
    or exists(select 1 from genesis_private.gc_estrutura_grupos h
      join genesis_private.gc_coordenacoes q on q.id=h.coordenacao
      where h.gc_id=g.gc_id and h.fim is null and q.fim is null and q.coordenador=u.pessoa_id))
 ), ultimos as (
  select g.gc_id,g.nome,g.campus_id,p.nome participante,last.dia,last.ausencias
  from grupos g join genesis_private.gc_participacoes v using(gc_id) join public.pessoas p using(pessoa_id)
  cross join lateral (
   select max(k.dia) dia,count(*) filter(where k.situacao='ausente') ausencias
   from (
    select coalesce(e.novo_horario::date,e.dia) dia,f.situacao
    from genesis_private.gc_frequencias f join genesis_private.gc_encontros_registros e using(encontro_id)
    where e.gc_id=g.gc_id and f.pessoa_id=p.pessoa_id and e.situacao='realizado'
     and e.dia>=(v.iniciada_em at time zone g.fuso_iana)::date and f.situacao<>'visitante'
    order by coalesce(e.novo_horario::date,e.dia) desc,e.dia desc limit 3
   ) k
  ) last where v.encerrada_em is null and last.ausencias=3
 )
 select coalesce(jsonb_agg(to_jsonb(u) order by u.dia desc,u.participante),'[]'::jsonb) from ultimos u
$$;
revoke all on function public.gc_alertas_ausencias() from public,anon,authenticated,service_role;
grant execute on function public.gc_alertas_ausencias() to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values('ausencias-consecutivas','Gestão de GCs','Líderes e coordenadores recebem alertas internos quando as três últimas frequências válidas foram ausências.',
 'Acompanhamento de participantes','0.5.0-rc.12','0.5.0-rc.13','A designar',date '2026-12-02');
