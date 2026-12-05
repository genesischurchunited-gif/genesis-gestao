-- Etapa 07 · A15-21 Jornada do Genesiano. Reutiliza processos_institucionais, versoes_processo e impactos_processos
-- e os helpers de Trilha, Batismo, GC e Café. Reversão: docs/homologacao-adendo-15-rc11.md §Reversão.

-- 1) Editor institucional: cada caminho aceita, opcionalmente, o tipo no fluxo e os componentes responsáveis do catálogo.
create or replace function public.salvar_processo_institucional(op uuid, alvo uuid, versao_base integer, edicao_base integer, conteudo_novo jsonb, acao text)
returns uuid language plpgsql security definer set search_path to ''
as $function$
declare
  v genesis_private.versoes_processo%rowtype;
  caminho jsonb;
  etapa jsonb;
  comando jsonb := jsonb_build_array(alvo,versao_base,edicao_base,conteudo_novo,acao);
  destino text;
  anterior uuid;
begin
  if not genesis_private.permite('gestao', null) then
    raise exception 'Edição institucional indisponível' using errcode = '42501';
  end if;
  if acao is null or acao not in ('salvar','encaminhar','publicar') then
    raise exception 'Ação editorial inválida' using errcode = '22023';
  end if;
  anterior := genesis_private.iniciar('editar_processo_institucional',op,comando);
  if anterior is not null then return anterior; end if;

  perform 1 from genesis_private.processos_institucionais p where p.processo_id = alvo for update;
  if not found then raise exception 'Processo indisponível' using errcode = '22023'; end if;
  select * into strict v from genesis_private.versoes_processo w where w.processo_id = alvo order by w.versao desc limit 1;
  if v.versao is distinct from versao_base or v.edicao is distinct from edicao_base then
    raise exception 'A versão mudou. Reabra o processo antes de editar.' using errcode = '40001';
  end if;

  if acao = 'salvar' then
    if jsonb_typeof(conteudo_novo) is distinct from 'object' or pg_column_size(conteudo_novo) > 50000 then
      raise exception 'Conteúdo editorial inválido' using errcode = '22023';
    end if;
    if jsonb_typeof(conteudo_novo->'descricao') is distinct from 'string'
      or nullif(btrim(conteudo_novo->>'descricao'),'') is null
      or jsonb_typeof(conteudo_novo->'caminhos') is distinct from 'array'
      or jsonb_typeof(conteudo_novo->'orientacoes') is distinct from 'array'
      or (conteudo_novo - array['descricao','caminhos','orientacoes']) <> '{}'::jsonb then
      raise exception 'Informe descrição, caminhos e orientações' using errcode = '22023';
    end if;
    if jsonb_array_length(conteudo_novo->'caminhos') not between 1 and 12
      or jsonb_array_length(conteudo_novo->'orientacoes') > 30 then
      raise exception 'Quantidade de caminhos ou orientações inválida' using errcode = '22023';
    end if;
    for caminho in select value from jsonb_array_elements(conteudo_novo->'caminhos') loop
      if jsonb_typeof(caminho) is distinct from 'object'
        or jsonb_typeof(caminho->'nome') is distinct from 'string'
        or nullif(btrim(caminho->>'nome'),'') is null
        or jsonb_typeof(caminho->'etapas') is distinct from 'array'
        or (caminho - array['nome','etapas','tipo','componentes']) <> '{}'::jsonb then
        raise exception 'Cada caminho precisa de nome e etapas' using errcode = '22023';
      end if;
      if caminho ? 'tipo' and (jsonb_typeof(caminho->'tipo') is distinct from 'string'
        or caminho->>'tipo' not in ('principal','alternativo','paralelo','facultativo','complementar')) then
        raise exception 'Tipo de caminho inválido' using errcode = '22023';
      end if;
      if caminho ? 'componentes' and (jsonb_typeof(caminho->'componentes') is distinct from 'array'
        or jsonb_array_length(caminho->'componentes') > 6
        or exists(select 1 from jsonb_array_elements(caminho->'componentes') c(value)
          where jsonb_typeof(c.value) is distinct from 'string'
            or not exists(select 1 from public.componentes_institucionais m where m.codigo=c.value #>> '{}'))) then
        raise exception 'Componentes do caminho inválidos' using errcode = '22023';
      end if;
      if jsonb_array_length(caminho->'etapas') not between 1 and 40 then
        raise exception 'Cada caminho precisa ter entre uma e 40 etapas' using errcode = '22023';
      end if;
      for etapa in select value from jsonb_array_elements(caminho->'etapas') loop
        if jsonb_typeof(etapa) is distinct from 'string' or nullif(btrim(etapa #>> '{}'),'') is null then
          raise exception 'Preencha todas as etapas' using errcode = '22023';
        end if;
      end loop;
    end loop;
    if exists (select 1 from jsonb_array_elements(conteudo_novo->'orientacoes') o(value)
      where jsonb_typeof(o.value) is distinct from 'string' or nullif(btrim(o.value #>> '{}'),'') is null) then
      raise exception 'Preencha todas as orientações' using errcode = '22023';
    end if;

    if v.estado in ('referencia','publicado') then
      insert into genesis_private.versoes_processo(processo_id,versao,estado,conteudo,autor_usuario_id)
        values(alvo,v.versao+1,'minuta',conteudo_novo,genesis_private.ator());
    else
      update genesis_private.versoes_processo w set
        conteudo=conteudo_novo, estado='minuta', edicao=w.edicao+1, autor_usuario_id=genesis_private.ator()
      where w.processo_id=alvo and w.versao=v.versao;
    end if;
  else
    if conteudo_novo is not null or (acao='encaminhar' and v.estado<>'minuta')
      or (acao='publicar' and v.estado<>'em_aprovacao') then
      raise exception 'Transição editorial indisponível' using errcode = '22023';
    end if;
    destino := case when acao='publicar' then 'publicado' else 'em_aprovacao' end;
    if destino='publicado' then
      update genesis_private.processos_institucionais p set responsavel_usuario_id=genesis_private.ator()
      where p.processo_id=alvo and p.responsavel_usuario_id is null;
    end if;
    update genesis_private.versoes_processo w set
      estado=destino, edicao=w.edicao+1,
      publicado_em=case when destino='publicado' then statement_timestamp() end,
      publicado_por_usuario_id=case when destino='publicado' then genesis_private.ator() end
    where w.processo_id=alvo and w.versao=v.versao;
  end if;
  perform genesis_private.auditar('editar_processo_institucional',op,comando,'processo_institucional',alvo,null,null);
  return alvo;
end;
$function$;

-- 2) Nova versão de referência da Jornada (próximo número livre), com o texto aprovado do A15-21, e alerta de revisão.
--    Os caminhos e orientações da versão vigente (A01) são preservados; os caminhos passam a "complementar".
--    Idempotente: o alerta de revisão do A15-21 marca a aplicação.
do $jornada$
declare p uuid; atual genesis_private.versoes_processo%rowtype; proxima integer;
begin
  select processo_id into p from genesis_private.processos_institucionais where codigo='jornada-acolhimento';
  if p is null or exists(select 1 from genesis_private.impactos_processos i where i.regra_codigo='jornada-acolhimento'
    and i.alteracao like 'A15-21:%') then return; end if;
  select * into strict atual from genesis_private.versoes_processo v where v.processo_id=p and v.estado in ('referencia','publicado')
    order by v.versao desc limit 1;
  select max(versao)+1 into proxima from genesis_private.versoes_processo where processo_id=p;
  insert into genesis_private.versoes_processo(processo_id,versao,estado,conteudo) values(p,proxima,'referencia',jsonb_build_object(
    'descricao','Processo institucional, visual e pastoral do acolhimento (Adendo 15, §8). Acompanhamento, Café, Trilha, Escola do Batismo e GC acontecem em paralelo, sem subordinação indevida.',
    'caminhos', jsonb_build_array(
      jsonb_build_object('nome','Acolhimento','tipo','principal','componentes',jsonb_build_array('connect'),
        'etapas',jsonb_build_array('Decisão por Jesus, quando aplicável','Sala Pastoral','Registro inicial no Connect')),
      jsonb_build_object('nome','Entrada pelo QR geral','tipo','alternativo','componentes',jsonb_build_array('connect'),
        'etapas',jsonb_build_array('QR geral, sem passar pela Sala Pastoral','Registro inicial no Connect')),
      jsonb_build_object('nome','Acompanhamento','tipo','paralelo','componentes',jsonb_build_array('connect'),
        'etapas',jsonb_build_array('Acompanhamento do Connect','Acompanhamento da Equipe Pastoral, em paralelo')),
      jsonb_build_object('nome','Café','tipo','facultativo','componentes',jsonb_build_array(),
        'etapas',jsonb_build_array('Convite ao Café','Participação facultativa')),
      jsonb_build_object('nome','Trilha','tipo','paralelo','componentes',jsonb_build_array('trilha'),
        'etapas',jsonb_build_array('Três aulas, em qualquer ordem','Cadastro Único e Termo, conforme regras vigentes','Gabinete Pastoral','Conclusão integral')),
      jsonb_build_object('nome','Escola do Batismo','tipo','paralelo','componentes',jsonb_build_array('batismo'),
        'etapas',jsonb_build_array('Interesse e preparação','Celebração agendada, que pode preceder a conclusão do curso','Confirmação condicionada às aulas')),
      jsonb_build_object('nome','GC','tipo','paralelo','componentes',jsonb_build_array('gc'),
        'etapas',jsonb_build_array('Participação em GC, sem obrigatoriedade de aguardar Café ou Trilha'))
    ) || coalesce((select jsonb_agg(c || jsonb_build_object('tipo','complementar')) from jsonb_array_elements(atual.conteudo->'caminhos') c),'[]'::jsonb),
    'orientacoes', (jsonb_build_array(
      'Aviso de privacidade e aceites são requisitos internos da etapa, não etapas espirituais centrais.',
      'O histórico individual distingue etapa facultativa de requisito obrigatório.',
      'Material público não imprime dados individuais sensíveis.'
    ) || coalesce(atual.conteudo->'orientacoes','[]'::jsonb))));
  insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao,situacao)
    values('jornada-acolhimento','Jornada Oficial de Acolhimento',
      'A15-21: fluxo vertical com ramos paralelos (Acompanhamento, Café facultativo, Trilha, Escola do Batismo e GC). Caminhos anteriores mantidos como complementares para revisão.',
      'docs/adendos/15-connect-cursos-jornada.md §8',atual.versao::text,proxima::text,'Gestão United',date '2026-12-05','necessita_revisao');
end
$jornada$;

-- 3) Histórico individual da Jornada: somente a própria pessoa, em qualquer modo. Não expõe Sala Pastoral, cuidado
--    confidencial nem dispensa de Gabinete (como trilha_minha). Situações: realizada, em_andamento, pendente,
--    nao_iniciada, facultativa, nao_aplicavel, dispensada.
create or replace function public.jornada_minha()
returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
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
      jsonb_build_object('etapa','Conclusão integral','situacao',case when (s->>'concluida')::boolean then 'realizada' else 'pendente' end))),
    jsonb_build_object('nome','Escola do Batismo','etapas',case
      when b='batizado' then jsonb_build_array(jsonb_build_object('etapa','Batismo confirmado','situacao','realizada'))
      when b='batizado_anterior' then jsonb_build_array(jsonb_build_object('etapa','Batismo anterior reconhecido','situacao','realizada'))
      when l is null then jsonb_build_array(jsonb_build_object('etapa','Interesse e preparação','situacao','nao_iniciada'))
      else jsonb_build_array(
        jsonb_build_object('etapa','Interesse e preparação','situacao',case when l->>'fase' in ('apto','agendado') then 'realizada' else 'em_andamento' end),
        jsonb_build_object('etapa','Celebração agendada','situacao',case when l->>'fase'='agendado' then 'realizada' else 'pendente' end),
        jsonb_build_object('etapa','Confirmação condicionada às aulas','situacao','pendente')) end),
    jsonb_build_object('nome','GC','etapas',jsonb_build_array(
      jsonb_build_object('etapa','Participação em GC','situacao',case when v_gc then 'realizada' else 'nao_iniciada' end)))
  ));
end $function$;
revoke all on function public.jornada_minha() from public, anon;
grant execute on function public.jornada_minha() to authenticated, service_role;