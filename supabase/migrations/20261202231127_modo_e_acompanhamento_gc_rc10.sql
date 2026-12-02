create function public.contexto_sessao_aplicacao() returns jsonb
language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('pessoas',public.contexto_pessoas(),'ficha',public.contexto_ficha_pessoas(),
   'campus_mapa',public.campus_mapa_institucional(),'modo',public.contexto_modo_sessao())
$$;
revoke all on function public.contexto_sessao_aplicacao() from public,anon,authenticated,service_role;
grant execute on function public.contexto_sessao_aplicacao() to authenticated;
create table genesis_private.gc_cobrancas (
 id uuid primary key default gen_random_uuid(),
 gc_id uuid not null references genesis_private.gcs(gc_id),
 dia date not null,
 autor uuid not null references genesis_private.usuarios(usuario_id),
 mensagem text check (mensagem is null or length(mensagem) between 1 and 500),
 criada_em timestamptz not null default statement_timestamp()
);
create index gc_cobrancas_encontro on genesis_private.gc_cobrancas(gc_id,dia,criada_em desc);
alter table genesis_private.gc_cobrancas enable row level security;
revoke all on genesis_private.gc_cobrancas from public,anon,authenticated,service_role;

create function public.gc_cobrar_encontro(op uuid,grupo uuid,dia_previsto date,mensagem text) returns uuid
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
   where s.inicio_utc<=statement_timestamp() and s.situacao in ('sem_registro','reagendado')) then
   raise exception 'O encontro não tem lançamento pendente' using errcode='22023';
 end if;
 insert into genesis_private.gc_cobrancas(gc_id,dia,autor,mensagem)
 values(grupo,dia_previsto,genesis_private.ator(),nullif(btrim(mensagem),'')) returning gc_cobrancas.id into id;
 perform genesis_private.auditar('gc_cobrar_encontro',op,comando,'gc_cobranca',id,campus,null);
 return id;
end;
$$;

create function public.gc_historico_cobrancas(grupo uuid,de date,ate date) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('dia',c.dia,'data',c.criada_em,'mensagem',c.mensagem,'autor',p.nome)
   order by c.criada_em desc),'[]'::jsonb)
 from genesis_private.gc_cobrancas c
 join genesis_private.usuarios u on u.usuario_id=c.autor
 left join public.pessoas p on p.pessoa_id=u.pessoa_id
 where genesis_private.gc_competencia(grupo)>0 and c.gc_id=grupo and ate-de between 0 and 93 and c.dia between de and ate
$$;

create function public.gc_meus_lembretes() returns jsonb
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
   where x.situacao in ('sem_registro','reagendado') and x.inicio_utc<=statement_timestamp()
 )
 select coalesce(jsonb_agg(to_jsonb(p) order by p.inicio_utc desc),'[]'::jsonb) from pendencias p
$$;

revoke all on function public.gc_cobrar_encontro(uuid,uuid,date,text),public.gc_historico_cobrancas(uuid,date,date),public.gc_meus_lembretes()
 from public,anon,authenticated,service_role;
grant execute on function public.gc_cobrar_encontro(uuid,uuid,date,text),public.gc_historico_cobrancas(uuid,date,date),public.gc_meus_lembretes() to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values('acompanhamento-gc','Gestão de GCs','Avisos no sistema após o horário previsto e registro de cobranças pela coordenação.',
 'Fluxo de encontros e pendências','0.5.0-rc.9','0.5.0-rc.10','A designar',date '2026-12-02');
