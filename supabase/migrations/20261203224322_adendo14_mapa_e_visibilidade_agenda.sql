alter table genesis_private.agenda_atividades drop constraint agenda_atividades_visibilidade_check;
alter table genesis_private.agenda_atividades add constraint agenda_atividades_visibilidade_check
  check (visibilidade in ('campus','gestao','publica','liderancas'));

create or replace function genesis_private.agenda_lideranca_campus(campus_alvo uuid)
returns boolean language sql stable security definer set search_path = ''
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
        )
      )
    );
$function$;
revoke all on function genesis_private.agenda_lideranca_campus(uuid) from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.agenda_consultar(campus_alvo uuid, de date, ate date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare igreja public.campus%rowtype; gerir boolean; lideranca boolean;
begin
  if not genesis_private.pode_consultar_mapa(campus_alvo) then
    raise exception 'Agenda indisponível para este campus' using errcode='42501';
  end if;
  if de is null or ate is null or ate<de or ate-de>70 then
    raise exception 'Período inválido para consulta da agenda' using errcode='22023';
  end if;
  select * into strict igreja from public.campus c where c.campus_id=campus_alvo;
  gerir:=genesis_private.pode_gerir_agenda(campus_alvo);
  lideranca:=genesis_private.agenda_lideranca_campus(campus_alvo);
  return jsonb_build_object('campus',igreja.nome,'fuso',igreja.fuso_iana,
    'hoje',(statement_timestamp() at time zone igreja.fuso_iana)::date,'gerir',gerir,
    'visibilidades',case when gerir then jsonb_build_array(
      jsonb_build_array('publica','Pública'),jsonb_build_array('campus','Todos os genesianos do campus'),
      jsonb_build_array('liderancas','Somente lideranças'),jsonb_build_array('gestao','Somente gestão do campus')
    ) end,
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
          and (gerir or ((a.visibilidade in ('campus','publica') or (lideranca and a.visibilidade='liderancas')) and a.estado in ('planejada','confirmada','realizada','cancelada')))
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
$function$;

CREATE OR REPLACE FUNCTION public.agenda_publica(de date, ate date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if de is null or ate is null or ate<de or ate-de>70 then
   raise exception 'Período inválido' using errcode='22023';
 end if;
 return coalesce((
   with publicacoes as (
     select d.titulo,d.descricao,c.nome as campus,
       coalesce(r.inicio_local,d.data_original+a.inicio_local::time) as inicio,a.fuso
     from genesis_private.agenda_divulgacoes d join genesis_private.agenda_atividades a using(atividade_id)
     join public.campus c using(campus_id)
     left join lateral (
       select r1.inicio_local,r1.cancelada from genesis_private.agenda_revisoes_ocorrencia r1
       where r1.atividade_id=a.atividade_id and r1.data_original=d.data_original order by r1.revisao desc limit 1
     ) r on true
     where d.publicada and a.visibilidade='campus' and a.estado='confirmada' and c.ativo
       and not coalesce(r.cancelada,false) and coalesce(r.inicio_local::date,d.data_original) between de and ate
     union all
     select a.titulo,a.descricao,c.nome,coalesce(r.inicio_local,d.data+a.inicio_local::time),a.fuso
     from genesis_private.agenda_atividades a join public.campus c using(campus_id)
     cross join lateral (
       select gs::date as data from generate_series(de::timestamp,ate::timestamp,interval '1 day') gs
       union select v.data_original from genesis_private.agenda_revisoes_ocorrencia v
       where v.atividade_id=a.atividade_id and v.inicio_local::date between de and ate
     ) d
     left join lateral (
       select v.inicio_local,v.cancelada from genesis_private.agenda_revisoes_ocorrencia v
       where v.atividade_id=a.atividade_id and v.data_original=d.data order by v.revisao desc limit 1
     ) r on true
     cross join lateral (select genesis_private.agenda_indice(a.inicio_local::date,d.data,a.frequencia,a.intervalo) i) idx
     where a.visibilidade='publica' and a.estado='confirmada' and c.ativo
       and not coalesce(r.cancelada,false) and coalesce(r.inicio_local::date,d.data) between de and ate
       and idx.i is not null and (a.limite_dia is null or d.data<=a.limite_dia)
       and genesis_private.agenda_no_limite(a.inicio_local::date,d.data,a.frequencia,idx.i,a.limite_quantidade)
   )
   select jsonb_agg(jsonb_build_object('titulo',titulo,'descricao',descricao,'campus',campus,'inicio',inicio,'fuso',fuso)
     order by inicio,titulo)
   from publicacoes where (inicio at time zone fuso) at time zone fuso=inicio
 ),'[]'::jsonb);
end;
$function$;

CREATE OR REPLACE FUNCTION public.mapa_institucional(campus_alvo uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
            'liderancas',case when m.codigo in ('midia','comunicacao') then coalesce((
              select jsonb_agg(jsonb_build_object('nome',p.nome) order by p.nome)
              from genesis_private.comunicacao_equipe e1 join public.pessoas p using(pessoa_id)
              where e1.campus_id=campus_alvo and e1.papel='lider'
                and e1.inicio<=statement_timestamp() and e1.fim is null
            ),'[]'::jsonb) else '[]'::jsonb end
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

CREATE OR REPLACE FUNCTION public.agenda_seguir(campus_alvo uuid, ocorrencia uuid, dia date, seguir boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare item jsonb; atividade uuid; id uuid:=genesis_private.ator();
begin
 if id is null or seguir is null then raise exception 'Conta indisponível' using errcode='42501'; end if;
 if not seguir then
   update genesis_private.agenda_compromissos s set ativo=false where s.usuario_id=id and s.ocorrencia_id=ocorrencia;
   return;
 end if;
 item:=genesis_private.agenda_resolver(campus_alvo,ocorrencia,dia);
 if item is null or item->>'fonte'<>'agenda' or item->>'estado' not in ('planejada','confirmada') then
   raise exception 'Ocorrência indisponível' using errcode='22023';
 end if;
 select a.atividade_id into atividade from genesis_private.agenda_atividades a
 where a.campus_id=campus_alvo and a.visibilidade in ('campus','publica')
   and md5('agenda:'||a.atividade_id||':'||coalesce(item#>>'{edicao,data_original}',dia::text))::uuid=ocorrencia;
 if atividade is null then
   select r.atividade_id into atividade from genesis_private.agenda_revisoes_ocorrencia r
   join genesis_private.agenda_atividades a using(atividade_id)
   where r.inicio_local::date=dia and a.campus_id=campus_alvo and a.visibilidade in ('campus','publica')
     and md5('agenda:'||r.atividade_id||':'||r.data_original)::uuid=ocorrencia limit 1;
 end if;
 if atividade is null then raise exception 'Ocorrência indisponível' using errcode='22023'; end if;
 insert into genesis_private.agenda_compromissos(usuario_id,ocorrencia_id,atividade_id,data_original)
 values(id,ocorrencia,atividade,coalesce((item#>>'{edicao,data_original}')::date,
   (select r.data_original from genesis_private.agenda_revisoes_ocorrencia r where r.atividade_id=atividade
     and md5('agenda:'||r.atividade_id||':'||r.data_original)::uuid=ocorrencia limit 1),dia))
 on conflict(usuario_id,ocorrencia_id) do update set ativo=true;
end;
$function$;

CREATE OR REPLACE FUNCTION public.agenda_minha(campus_alvo uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid:=genesis_private.ator();
begin
 if not genesis_private.pode_consultar_mapa(campus_alvo) then
   raise exception 'Agenda indisponível para este campus' using errcode='42501';
 end if;
 return jsonb_build_object(
  'compromissos',coalesce((select jsonb_agg(jsonb_build_object('id',s.ocorrencia_id) order by s.ocorrencia_id)
    from genesis_private.agenda_compromissos s join genesis_private.agenda_atividades a using(atividade_id)
    where s.usuario_id=id and s.ativo and a.campus_id=campus_alvo and a.visibilidade in ('campus','publica')),'[]'::jsonb),
  'avisos',coalesce((select jsonb_agg(jsonb_build_object('id',n.ocorrencia_id,'revisao',n.revisao,
     'cancelada',n.cancelada,'data',n.criado_em) order by n.criado_em desc)
    from (select n.* from genesis_private.agenda_avisos n
      join genesis_private.agenda_compromissos s using(usuario_id,ocorrencia_id)
      join genesis_private.agenda_atividades a using(atividade_id)
      where n.usuario_id=id and s.ativo and n.campus_id=campus_alvo and a.visibilidade in ('campus','publica')
        and n.lido_em is null order by n.criado_em desc limit 30) n),'[]'::jsonb));
end;
$function$;

CREATE OR REPLACE FUNCTION genesis_private.agenda_notificar_ocorrencia()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 insert into genesis_private.agenda_avisos(usuario_id,ocorrencia_id,revisao,campus_id,cancelada)
 select s.usuario_id,s.ocorrencia_id,new.revisao,a.campus_id,new.cancelada
 from genesis_private.agenda_compromissos s join genesis_private.agenda_atividades a using(atividade_id)
 where s.atividade_id=new.atividade_id and s.data_original=new.data_original and s.ativo and a.visibilidade in ('campus','publica')
 on conflict do nothing;
 return new;
end;
$function$;
