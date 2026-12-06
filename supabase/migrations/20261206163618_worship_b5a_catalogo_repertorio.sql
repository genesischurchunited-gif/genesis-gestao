-- Worship B5a · catálogo musical do campus e repertório por ocorrência (A10 §§8–13; Complemento Worship v1.0 §3 e deliberações 2 e 3;
-- matriz W12–W15, W18). Cada campus tem catálogo próprio. Um repertório por ocorrência da Agenda, em versões imutáveis: o Condutor
-- escalado e a liderança propõem; só a liderança principal do Worship Vocal homologa; a versão homologada vale até nova homologação.
-- Itens guardam cópia da música (nome, intérprete, link, tom original) para preservar o histórico quando o catálogo muda.
create table genesis_private.musicas (
  musica_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  nome text not null check (char_length(btrim(nome)) between 1 and 160),
  interprete text check (interprete is null or char_length(btrim(interprete)) between 1 and 160),
  link text check (link is null or (char_length(link)<=500 and link ~* '^https?://[^\s]+$')),
  tom_original text check (tom_original is null or char_length(btrim(tom_original)) between 1 and 12),
  ativa boolean not null default true,
  criada_por uuid not null references genesis_private.usuarios(usuario_id),
  criada_em timestamptz not null default statement_timestamp(),
  atualizada_por uuid references genesis_private.usuarios(usuario_id),
  atualizada_em timestamptz
);
create unique index musicas_campus_nome on genesis_private.musicas(campus_id,lower(btrim(nome)),lower(coalesce(btrim(interprete),'')));

create table genesis_private.repertorio_versoes (
  versao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  ocorrencia_id uuid not null,
  dia date not null,
  titulo text not null,
  inicio_utc timestamptz not null,
  versao integer not null check (versao>0),
  itens jsonb not null check (jsonb_typeof(itens)='array'),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  criada_em timestamptz not null default statement_timestamp(),
  homologada_por uuid references genesis_private.usuarios(usuario_id),
  homologada_em timestamptz,
  unique (ocorrencia_id,versao),
  check ((homologada_por is null)=(homologada_em is null))
);
alter table genesis_private.musicas enable row level security;
alter table genesis_private.repertorio_versoes enable row level security;
revoke all on genesis_private.musicas, genesis_private.repertorio_versoes from public, anon, authenticated;

-- Deliberação 2: homologa a liderança principal vigente do Worship Vocal no campus (Modo Gestão). A liderança compartilhada
-- depende de competência equivalente ainda não modelada; Instrumental, admin e eixo não homologam pelo cargo.
create or replace function genesis_private.repertorio_homologador(campus uuid)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select genesis_private.connect_pessoa() is not null and exists(select 1 from genesis_private.ministerio_liderancas l
    join public.componentes_institucionais c on c.componente_id=l.componente_id and c.codigo='worship_vocal' and c.ativo
    where l.campus_id=campus and l.pessoa_id=genesis_private.connect_pessoa() and l.classe='principal'
      and l.inicio_em<=statement_timestamp() and (l.fim_em is null or l.fim_em>statement_timestamp()))
$function$;

-- A10 §9: função "Condutor do Culto" do Worship Vocal (nome do catálogo institucional aprovado).
create or replace function genesis_private.funcao_condutor(funcao uuid)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select exists(select 1 from genesis_private.funcoes_ministeriais f join public.componentes_institucionais c using(componente_id)
    where f.funcao_id=funcao and c.codigo='worship_vocal' and lower(btrim(f.nome))='condutor do culto')
$function$;

-- Condutor escalado (designação publicada e vigente) na ocorrência, em qualquer modo de sessão.
create or replace function genesis_private.repertorio_condutor(campus uuid, ocorrencia uuid)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select genesis_private.curso_pessoa() is not null and exists(select 1 from genesis_private.escala_designacoes d
    where d.campus_id=campus and d.ocorrencia_id=ocorrencia and d.pessoa_id=genesis_private.curso_pessoa()
      and d.publicada_em is not null and d.removida_em is null and d.resposta is distinct from 'recusada' and genesis_private.funcao_condutor(d.funcao_id))
$function$;

-- A10 §9: o líder do Worship tem autonomia sobre catálogo e repertórios (liderança vigente do Vocal ou quem a designa).
create or replace function genesis_private.repertorio_lider(campus uuid)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select coalesce(genesis_private.escala_editor(campus,(select c.componente_id from public.componentes_institucionais c where c.codigo='worship_vocal')),false)
$function$;

-- A10 §12: leitura da versão homologada por quem edita, pela liderança Instrumental e de Mídia e por quem está escalado
-- (publicado) no Worship ou na Mídia daquela ocorrência.
create or replace function genesis_private.repertorio_leitor(campus uuid, ocorrencia uuid)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select genesis_private.repertorio_lider(campus) or genesis_private.repertorio_condutor(campus,ocorrencia)
    or exists(select 1 from public.componentes_institucionais c where c.codigo in ('worship_instrumental','midia') and genesis_private.escala_editor(campus,c.componente_id))
    or exists(select 1 from genesis_private.escala_designacoes d join public.componentes_institucionais c on c.componente_id=d.componente_id
      where d.campus_id=campus and d.ocorrencia_id=ocorrencia and d.pessoa_id=genesis_private.curso_pessoa()
        and d.publicada_em is not null and d.removida_em is null and d.resposta is distinct from 'recusada'
        and c.codigo in ('worship_vocal','worship_instrumental','midia'))
$function$;
revoke all on function genesis_private.repertorio_homologador(uuid), genesis_private.funcao_condutor(uuid), genesis_private.repertorio_condutor(uuid,uuid),
  genesis_private.repertorio_lider(uuid), genesis_private.repertorio_leitor(uuid,uuid) from public, anon, authenticated;

-- Catálogo do campus: líder e Condutor escalado em ocorrência futura do campus consultam; inativas só para o líder.
create or replace function public.musicas_catalogo(campus uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare lider boolean:=genesis_private.repertorio_lider(campus);
begin
  if not lider and not exists(select 1 from genesis_private.escala_designacoes d where d.campus_id=campus and d.pessoa_id=genesis_private.curso_pessoa()
      and d.publicada_em is not null and d.removida_em is null and d.inicio_utc>statement_timestamp()-interval '1 day' and genesis_private.funcao_condutor(d.funcao_id)) then
    raise exception 'Catálogo indisponível' using errcode='42501';
  end if;
  return jsonb_build_object('pode_gerir',lider,'musicas',coalesce((select jsonb_agg(jsonb_build_object('musica_id',m.musica_id,'nome',m.nome,'interprete',m.interprete,
      'link',m.link,'tom_original',m.tom_original,'ativa',m.ativa) order by lower(m.nome),lower(coalesce(m.interprete,'')))
    from genesis_private.musicas m where m.campus_id=campus and (m.ativa or lider)),'[]'::jsonb));
end $function$;

-- Cadastro e edição (A10 §§8–9): o líder cria, edita e retira; o Condutor escalado só acrescenta músicas novas.
create or replace function public.musica_salvar(op uuid, campus uuid, musica uuid, nome text, interprete text default null, link text default null,
  tom_original text default null, ativa boolean default true)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare lider boolean:=genesis_private.repertorio_lider(campus); id uuid;
  cmd jsonb:=jsonb_build_array(campus,musica,btrim(nome),nullif(btrim(interprete),''),nullif(btrim(link),''),nullif(btrim(tom_original),''),ativa);
begin
  if not lider and (musica is not null or ativa is distinct from true or not exists(select 1 from genesis_private.escala_designacoes d where d.campus_id=campus
      and d.pessoa_id=genesis_private.curso_pessoa() and d.publicada_em is not null and d.removida_em is null and d.inicio_utc>statement_timestamp()-interval '1 day'
      and genesis_private.funcao_condutor(d.funcao_id))) then
    raise exception 'Catálogo indisponível' using errcode='42501';
  end if;
  id:=genesis_private.iniciar('musica_salvar',op,cmd);
  if id is not null then return id; end if;
  begin
    if musica is null then
      insert into genesis_private.musicas(campus_id,nome,interprete,link,tom_original,criada_por)
        values(campus,btrim(nome),nullif(btrim(interprete),''),nullif(btrim(link),''),nullif(btrim(tom_original),''),genesis_private.ator()) returning musica_id into id;
    else
      update genesis_private.musicas m set nome=btrim(musica_salvar.nome),interprete=nullif(btrim(musica_salvar.interprete),''),link=nullif(btrim(musica_salvar.link),''),
          tom_original=nullif(btrim(musica_salvar.tom_original),''),ativa=coalesce(musica_salvar.ativa,true),atualizada_por=genesis_private.ator(),atualizada_em=statement_timestamp()
        where m.musica_id=musica and m.campus_id=campus returning musica_id into id;
      if id is null then raise exception 'Música indisponível' using errcode='22023'; end if;
    end if;
  exception
    when unique_violation then raise exception 'Esta música já está no catálogo do campus' using errcode='22023';
    when check_violation then raise exception 'Revise nome, intérprete, link (http ou https) e tom original' using errcode='22023';
  end;
  perform genesis_private.auditar('musica_salvar',op,cmd,'musica',id,campus,null);
  return id;
end $function$;

-- Normaliza e valida os itens (A10 §11): música ou medley (2 ou mais músicas, repetição permitida); tom de execução opcional por música.
create or replace function genesis_private.repertorio_itens(campus uuid, itens jsonb)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare it jsonb; sub jsonb; saida jsonb:='[]'; internos jsonb; m genesis_private.musicas%rowtype;
begin
  if itens is null or jsonb_typeof(itens)<>'array' or jsonb_array_length(itens)>60 then raise exception 'Repertório inválido' using errcode='22023'; end if;
  for it in select value from jsonb_array_elements(itens) loop
    if it->>'tipo'='medley' then
      if jsonb_typeof(it->'itens')<>'array' or jsonb_array_length(it->'itens') not between 2 and 30 then
        raise exception 'O medley precisa de pelo menos duas músicas' using errcode='22023';
      end if;
      internos:='[]';
      for sub in select value from jsonb_array_elements(it->'itens') loop
        select * into m from genesis_private.musicas x where x.musica_id=(sub->>'musica_id')::uuid and x.campus_id=campus and x.ativa;
        if m.musica_id is null then raise exception 'Música indisponível no catálogo do campus' using errcode='22023'; end if;
        if char_length(btrim(coalesce(sub->>'tom','')))>12 then raise exception 'Tom de execução com até 12 caracteres' using errcode='22023'; end if;
        internos:=internos||jsonb_build_array(jsonb_build_object('musica_id',m.musica_id,'nome',m.nome,'interprete',m.interprete,'link',m.link,
          'tom_original',m.tom_original,'tom',nullif(btrim(sub->>'tom'),'')));
      end loop;
      saida:=saida||jsonb_build_array(jsonb_build_object('tipo','medley','itens',internos));
    else
      select * into m from genesis_private.musicas x where x.musica_id=(it->>'musica_id')::uuid and x.campus_id=campus and x.ativa;
      if m.musica_id is null then raise exception 'Música indisponível no catálogo do campus' using errcode='22023'; end if;
      if char_length(btrim(coalesce(it->>'tom','')))>12 then raise exception 'Tom de execução com até 12 caracteres' using errcode='22023'; end if;
      saida:=saida||jsonb_build_array(jsonb_build_object('tipo','musica','musica_id',m.musica_id,'nome',m.nome,'interprete',m.interprete,'link',m.link,
        'tom_original',m.tom_original,'tom',nullif(btrim(it->>'tom'),'')));
    end if;
  end loop;
  if jsonb_array_length(saida)=0 then raise exception 'Inclua ao menos uma música' using errcode='22023'; end if;
  return saida;
exception when invalid_text_representation then raise exception 'Música indisponível no catálogo do campus' using errcode='22023';
end $function$;
revoke all on function genesis_private.repertorio_itens(uuid,jsonb) from public, anon, authenticated;

-- Nova versão do repertório (A10 §10). Quem homologa pode salvar já homologando; demais propostas aguardam homologação.
create or replace function public.repertorio_salvar(op uuid, campus uuid, ocorrencia uuid, dia date, itens jsonb, homologar boolean default false)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare item jsonb; norm jsonb; v int; id uuid; hom boolean:=genesis_private.repertorio_homologador(campus);
  cmd jsonb:=jsonb_build_array(campus,ocorrencia,dia,itens,homologar);
begin
  if not (genesis_private.repertorio_lider(campus) or genesis_private.repertorio_condutor(campus,ocorrencia)) then
    raise exception 'Repertório indisponível' using errcode='42501';
  end if;
  if coalesce(homologar,false) and not hom then raise exception 'Somente a liderança do Worship Vocal homologa o repertório' using errcode='42501'; end if;
  id:=genesis_private.iniciar('repertorio_salvar',op,cmd);
  if id is not null then return id; end if;
  item:=genesis_private.agenda_resolver(campus,ocorrencia,dia);
  if item is null or item->>'estado' in ('cancelada','realizada') then raise exception 'Ocorrência indisponível para repertório' using errcode='22023'; end if;
  norm:=genesis_private.repertorio_itens(campus,itens);
  perform pg_advisory_xact_lock(19472028,hashtext(ocorrencia::text));
  select coalesce(max(r.versao),0)+1 into v from genesis_private.repertorio_versoes r where r.ocorrencia_id=ocorrencia;
  insert into genesis_private.repertorio_versoes(campus_id,ocorrencia_id,dia,titulo,inicio_utc,versao,itens,autor,homologada_por,homologada_em)
    values(campus,ocorrencia,dia,item->>'titulo',(item->>'inicio_utc')::timestamptz,v,norm,genesis_private.ator(),
      case when homologar then genesis_private.ator() end,case when homologar then statement_timestamp() end) returning versao_id into id;
  perform genesis_private.auditar('repertorio_salvar',op,cmd,'repertorio_versao',id,campus,null);
  return id;
end $function$;

-- Homologa a proposta mais recente (A10 §10; W14). Versões anteriores ficam no histórico.
create or replace function public.repertorio_homologar(op uuid, campus uuid, versao uuid)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare r genesis_private.repertorio_versoes%rowtype; id uuid; cmd jsonb:=jsonb_build_array(campus,versao);
begin
  if not genesis_private.repertorio_homologador(campus) then raise exception 'Somente a liderança do Worship Vocal homologa o repertório' using errcode='42501'; end if;
  id:=genesis_private.iniciar('repertorio_homologar',op,cmd);
  if id is not null then return id; end if;
  select * into r from genesis_private.repertorio_versoes x where x.versao_id=versao and x.campus_id=campus for update;
  if r.versao_id is null then raise exception 'Versão indisponível' using errcode='22023'; end if;
  perform pg_advisory_xact_lock(19472028,hashtext(r.ocorrencia_id::text));
  if r.homologada_em is not null then raise exception 'Esta versão já está homologada' using errcode='22023'; end if;
  if exists(select 1 from genesis_private.repertorio_versoes x where x.ocorrencia_id=r.ocorrencia_id and x.versao>r.versao) then
    raise exception 'Há uma proposta mais recente; homologue a última versão' using errcode='22023';
  end if;
  update genesis_private.repertorio_versoes x set homologada_por=genesis_private.ator(),homologada_em=statement_timestamp() where x.versao_id=versao;
  perform genesis_private.auditar('repertorio_homologar',op,cmd,'repertorio_versao',versao,campus,null);
  return versao;
end $function$;

-- Visão do repertório da ocorrência: homologada vigente para os leitores; proposta pendente e histórico para quem edita.
-- A10 §13: urgente quando faltam 24 horas ou menos e não há versão homologada ou há proposta pendente (sem bloquear o culto).
create or replace function public.repertorio_culto(campus uuid, ocorrencia uuid, dia date)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare edita boolean:=genesis_private.repertorio_lider(campus) or genesis_private.repertorio_condutor(campus,ocorrencia);
  hom genesis_private.repertorio_versoes%rowtype; prop genesis_private.repertorio_versoes%rowtype; item jsonb;
begin
  if not genesis_private.repertorio_leitor(campus,ocorrencia) then raise exception 'Repertório indisponível' using errcode='42501'; end if;
  item:=genesis_private.agenda_resolver(campus,ocorrencia,dia);
  if item is null then raise exception 'Ocorrência indisponível' using errcode='22023'; end if;
  select * into hom from genesis_private.repertorio_versoes r where r.ocorrencia_id=ocorrencia and r.campus_id=campus and r.homologada_em is not null order by r.versao desc limit 1;
  select * into prop from genesis_private.repertorio_versoes r where r.ocorrencia_id=ocorrencia and r.campus_id=campus and r.homologada_em is null
    and r.versao>coalesce(hom.versao,0) order by r.versao desc limit 1;
  return jsonb_build_object('ocorrencia',jsonb_build_object('id',ocorrencia,'dia',dia,'titulo',item->>'titulo','inicio_local',item->>'inicio_local','fim_local',item->>'fim_local'),
    'pode_editar',edita,'pode_homologar',genesis_private.repertorio_homologador(campus),
    'urgente',(item->>'inicio_utc')::timestamptz>statement_timestamp() and (item->>'inicio_utc')::timestamptz<=statement_timestamp()+interval '24 hours'
      and (hom.versao_id is null or prop.versao_id is not null),
    'homologada',case when hom.versao_id is null then null else jsonb_build_object('versao_id',hom.versao_id,'versao',hom.versao,'itens',hom.itens,
      'homologada_em',hom.homologada_em,'por',(select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id=hom.homologada_por)) end,
    'proposta',case when not edita or prop.versao_id is null then null else jsonb_build_object('versao_id',prop.versao_id,'versao',prop.versao,'itens',prop.itens,
      'criada_em',prop.criada_em,'autor',(select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id=prop.autor)) end,
    'historico',case when not edita then '[]'::jsonb else coalesce((select jsonb_agg(jsonb_build_object('versao',r.versao,'criada_em',r.criada_em,
      'homologada',r.homologada_em is not null,'autor',(select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id=r.autor)) order by r.versao desc)
      from genesis_private.repertorio_versoes r where r.ocorrencia_id=ocorrencia and r.campus_id=campus),'[]'::jsonb) end);
end $function$;

revoke all on function public.musicas_catalogo(uuid), public.musica_salvar(uuid,uuid,uuid,text,text,text,text,boolean),
  public.repertorio_salvar(uuid,uuid,uuid,date,jsonb,boolean), public.repertorio_homologar(uuid,uuid,uuid), public.repertorio_culto(uuid,uuid,date) from public, anon;
grant execute on function public.musicas_catalogo(uuid), public.musica_salvar(uuid,uuid,uuid,text,text,text,text,boolean),
  public.repertorio_salvar(uuid,uuid,uuid,date,jsonb,boolean), public.repertorio_homologar(uuid,uuid,uuid), public.repertorio_culto(uuid,uuid,date) to authenticated;
