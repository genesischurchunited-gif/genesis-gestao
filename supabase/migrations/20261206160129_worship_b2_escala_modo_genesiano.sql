-- Worship B2 · correção: a pessoa escalada responde e consulta a própria escala também no Modo Genesiano (A05 §§53–56).
-- connect_pessoa() é nula no Modo Genesiano; as funções do integrante passam a usar curso_pessoa() (sessão válida, qualquer modo).
-- A elaboração continua restrita ao Modo Gestão (escala_editor). Assinaturas e permissões inalteradas.
create or replace function public.escala_responder(op uuid, designacao uuid, resposta text)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare d genesis_private.escala_designacoes%rowtype; id uuid; cmd jsonb:=jsonb_build_array(designacao,resposta);
begin
  select * into d from genesis_private.escala_designacoes x where x.designacao_id=designacao;
  if d.designacao_id is null or d.pessoa_id is distinct from genesis_private.curso_pessoa() or d.publicada_em is null or d.removida_em is not null then
    raise exception 'Designação indisponível' using errcode='42501';
  end if;
  if resposta not in ('confirmada','recusada') then raise exception 'Resposta inválida' using errcode='22023'; end if;
  if d.inicio_utc<=statement_timestamp() then raise exception 'A atividade já começou; fale com a liderança' using errcode='22023'; end if;
  id:=genesis_private.iniciar('escala_responder',op,cmd);
  if id is not null then return id; end if;
  update genesis_private.escala_designacoes x set resposta=escala_responder.resposta,respondida_em=statement_timestamp()
    where x.designacao_id=designacao returning designacao_id into id;
  perform genesis_private.auditar('escala_responder',op,cmd,'escala_designacao',id,d.campus_id,null);
  return id;
end $function$;

create or replace function public.escala_culto(campus uuid, ocorrencia uuid, dia date)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare eu uuid:=genesis_private.curso_pessoa(); item jsonb; grupos text[]; comps uuid[];
begin
  if eu is null then raise exception 'Escala indisponível' using errcode='42501'; end if;
  select coalesce(array_agg(distinct genesis_private.escala_grupo(m.componente_id)),'{}') into grupos
    from public.componentes_institucionais m
   where genesis_private.escala_editor(campus,m.componente_id)
      or exists(select 1 from genesis_private.escala_designacoes d where d.ocorrencia_id=ocorrencia and d.campus_id=campus
        and d.pessoa_id=eu and d.componente_id=m.componente_id and d.publicada_em is not null and d.removida_em is null);
  if cardinality(grupos)=0 then raise exception 'Escala indisponível' using errcode='42501'; end if;
  item:=genesis_private.agenda_resolver(campus,ocorrencia,dia);
  if item is null then raise exception 'Ocorrência indisponível' using errcode='22023'; end if;
  select coalesce(array_agg(m.componente_id order by m.nome),'{}') into comps from public.componentes_institucionais m
   where m.ativo and genesis_private.escala_grupo(m.componente_id)=any(grupos)
     and (genesis_private.escala_editor(campus,m.componente_id) or exists(select 1 from genesis_private.escala_designacoes d
       where d.ocorrencia_id=ocorrencia and d.campus_id=campus and d.componente_id=m.componente_id and d.publicada_em is not null and d.removida_em is null));
  return jsonb_build_object('ocorrencia',jsonb_build_object('id',ocorrencia,'dia',dia,'titulo',item->>'titulo','inicio_local',item->>'inicio_local',
      'fim_local',item->>'fim_local','estado',item->>'estado'),
    'ministerios',coalesce((select jsonb_agg(x.j order by x.nome) from (
      select m.nome, jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,'pode_editar',ed.ok,
        'estado',case
          when not exists(select 1 from genesis_private.escala_designacoes d where d.ocorrencia_id=ocorrencia and d.componente_id=m.componente_id and d.removida_em is null) then 'sem_designacoes'
          when not exists(select 1 from genesis_private.escala_designacoes d where d.ocorrencia_id=ocorrencia and d.componente_id=m.componente_id and d.removida_em is null and d.publicada_em is not null) then 'rascunho'
          when exists(select 1 from genesis_private.escala_designacoes d where d.ocorrencia_id=ocorrencia and d.componente_id=m.componente_id and d.removida_em is null and d.publicada_em is null) then 'publicada_com_alteracoes'
          else 'publicada' end,
        'vagas',coalesce((select jsonb_agg(jsonb_build_object('funcao_id',n.funcao_id,'funcao',f.nome,'vagas',n.vagas,
            'preenchidas',(select count(*) from genesis_private.escala_designacoes d where d.ocorrencia_id=ocorrencia and d.funcao_id=n.funcao_id
              and d.removida_em is null and d.resposta is distinct from 'recusada')) order by f.nome)
          from (select distinct on(v.funcao_id) v.funcao_id,v.vagas from genesis_private.escala_necessidades v
                 where v.ocorrencia_id=ocorrencia and v.campus_id=campus order by v.funcao_id,v.versao desc) n
          join genesis_private.funcoes_ministeriais f on f.funcao_id=n.funcao_id where f.componente_id=m.componente_id and n.vagas>0),'[]'::jsonb),
        'designacoes',coalesce((select jsonb_agg(jsonb_build_object('designacao_id',d.designacao_id,'pessoa_id',d.pessoa_id,'nome',p.nome,
            'funcao_id',d.funcao_id,'funcao',f.nome,'publicada',d.publicada_em is not null,'resposta',d.resposta,'prazo',d.prazo_confirmacao,
            'bloqueada',case when ed.ok then cardinality(genesis_private.servico_pendencias(campus,d.pessoa_id,d.componente_id,d.funcao_id))>0 end,
            'disponibilidade_informada',case when ed.ok then exists(select 1 from genesis_private.disponibilidade_ministerial x
              where x.pessoa_id=d.pessoa_id and x.ativa and x.tipo in ('habitual','indisponivel')) end) order by f.nome,p.nome)
          from genesis_private.escala_designacoes d join public.pessoas p using(pessoa_id) join genesis_private.funcoes_ministeriais f on f.funcao_id=d.funcao_id
          where d.ocorrencia_id=ocorrencia and d.campus_id=campus and d.componente_id=m.componente_id and d.removida_em is null
            and (ed.ok or d.publicada_em is not null)),'[]'::jsonb),
        'candidatos',case when ed.ok then coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',v.pessoa_id,'nome',p.nome,
            'funcoes',(select coalesce(jsonb_agg(jsonb_build_object('funcao_id',f.funcao_id,'nome',fm.nome) order by fm.nome),'[]'::jsonb)
              from genesis_private.ministerio_vinculo_funcoes f join genesis_private.funcoes_ministeriais fm using(funcao_id)
              where f.vinculo_id=v.vinculo_id and f.fim_em is null and fm.ativo),
            'pendencias',to_jsonb(genesis_private.servico_pendencias(campus,v.pessoa_id,m.componente_id,null))) order by p.nome)
          from genesis_private.ministerio_vinculos v join public.pessoas p using(pessoa_id)
          where v.campus_id=campus and v.componente_id=m.componente_id and v.fim_em is null),'[]'::jsonb) else '[]'::jsonb end) j
      from public.componentes_institucionais m cross join lateral (select genesis_private.escala_editor(campus,m.componente_id) ok) ed
      where m.componente_id=any(comps)) x),'[]'::jsonb));
end $function$;

create or replace function public.minha_escala()
 returns jsonb language sql stable security definer set search_path to ''
as $function$
  select coalesce(jsonb_agg(jsonb_build_object('designacao_id',d.designacao_id,'campus_id',d.campus_id,'campus',c.nome,'ocorrencia_id',d.ocorrencia_id,
      'dia',d.dia,'titulo',d.titulo,'inicio_local',d.inicio_local,'ministerio',m.nome,'funcao',f.nome,'resposta',d.resposta,'prazo',d.prazo_confirmacao,
      'iniciada',d.inicio_utc<=statement_timestamp()) order by d.inicio_utc),'[]'::jsonb)
  from genesis_private.escala_designacoes d join public.campus c using(campus_id)
  join public.componentes_institucionais m on m.componente_id=d.componente_id join genesis_private.funcoes_ministeriais f on f.funcao_id=d.funcao_id
  where d.pessoa_id=genesis_private.curso_pessoa() and d.publicada_em is not null and d.removida_em is null
    and d.inicio_utc>=statement_timestamp()-interval '1 day'
$function$;
