create function genesis_private.pode_consultar_mapa(campus_alvo uuid) returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.campus c
    where c.campus_id = campus_alvo and c.ativo and (
      genesis_private.permite('ler', c.campus_id) or exists (
        select 1 from genesis_private.usuarios u
        join genesis_private.vinculos_pessoa_campus v using (pessoa_id)
        join lateral (
          select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h where h.pessoa_id = u.pessoa_id
          order by h.sequencia desc limit 1
        ) situacao on situacao.situacao_codigo in ('genesiano','genesiano_membro')
        where u.usuario_id = genesis_private.ator() and v.campus_id = c.campus_id
          and v.inicio_em <= statement_timestamp()
          and (v.fim_em is null or v.fim_em > statement_timestamp())
      )
    )
  )
$$;

create function public.campus_mapa_institucional() returns jsonb
language sql stable security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'campus_id', c.campus_id, 'nome', c.nome
  ) order by c.nome), '[]'::jsonb)
  from public.campus c where genesis_private.pode_consultar_mapa(c.campus_id)
$$;

create table genesis_private.processos_institucionais (
  processo_id uuid primary key default gen_random_uuid(),
  codigo text not null unique check (codigo ~ '^[a-z0-9][a-z0-9-]*$'),
  nome text not null,
  organizacao_id uuid not null references public.organizacoes(organizacao_id),
  eixo_id uuid references public.eixos(eixo_id),
  classificacao text not null default 'gestao_united' check (classificacao in ('genesianos','gestao_united')),
  responsavel_usuario_id uuid references genesis_private.usuarios(usuario_id)
);

create table genesis_private.versoes_processo (
  processo_id uuid not null references genesis_private.processos_institucionais(processo_id),
  versao integer not null check (versao > 0),
  estado text not null check (estado in ('referencia','minuta','em_aprovacao','publicado')),
  conteudo jsonb not null,
  edicao integer not null default 1,
  autor_usuario_id uuid references genesis_private.usuarios(usuario_id),
  publicado_em timestamptz,
  publicado_por_usuario_id uuid references genesis_private.usuarios(usuario_id),
  primary key (processo_id, versao),
  check ((estado = 'publicado') = (publicado_em is not null and publicado_por_usuario_id is not null))
);
create unique index versoes_processo_aberta on genesis_private.versoes_processo(processo_id)
  where estado in ('minuta','em_aprovacao');

alter table genesis_private.processos_institucionais enable row level security;
alter table genesis_private.versoes_processo enable row level security;
revoke all on table genesis_private.processos_institucionais, genesis_private.versoes_processo
  from public, anon, authenticated, service_role;

create function public.mapa_institucional(campus_alvo uuid) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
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
            'tipo', m.tipo, 'idade_minima_servico', m.idade_minima_servico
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
$$;

revoke all on function genesis_private.pode_consultar_mapa(uuid) from public, anon, authenticated, service_role;
revoke all on function public.campus_mapa_institucional(), public.mapa_institucional(uuid) from public, anon, authenticated, service_role;
grant execute on function public.campus_mapa_institucional(), public.mapa_institucional(uuid) to authenticated;

-- Conteúdo do Adendo 03, §§30–33. A referência de homologação não é uma publicação documental.
with processo as (
  insert into genesis_private.processos_institucionais(codigo,nome,organizacao_id,eixo_id,classificacao)
  select 'jornada-acolhimento','Jornada Oficial de Acolhimento', e.organizacao_id,e.eixo_id,'genesianos'
  from public.eixos e join public.componentes_institucionais m using (eixo_id)
  where m.codigo = 'connect'
  returning processo_id
)
insert into genesis_private.versoes_processo(processo_id,versao,estado,conteudo)
select processo_id,1,'referencia',$jornada$
{
 "descricao":"Orientação institucional sobre os caminhos do acolhimento.",
 "caminhos":[
  {"nome":"Cadastro antes da Trilha","etapas":[
   "Acolhimento","Ciência do Aviso de Privacidade antes da coleta","Novo cadastro","Situação Em aprovação",
   "Participação na Trilha","Assinatura do Termo de Compromisso no último ato das aulas","Aprovação administrativa",
   "Gabinete de Ambientação","Continuidade da jornada"]},
  {"nome":"Trilha antes do cadastro","etapas":[
   "Acolhimento","Ciência do Aviso de Privacidade antes da coleta","Registro simplificado da Trilha","Participação nas aulas",
   "Novo cadastro em tempo hábil para assinatura","Integração do histórico",
   "Assinatura do Termo de Compromisso no último ato das aulas","Aprovação administrativa","Gabinete de Ambientação","Continuidade da jornada"]},
  {"nome":"Menores","etapas":[
   "Aviso de Privacidade","Novo cadastro pelo responsável","Validação da responsabilidade legal",
   "Termo de Compromisso assinado pelo responsável","Autorização facultativa de imagem e voz","Aprovação cadastral",
   "Jornada adequada à idade","Autorização geral de serviço ministerial antes do primeiro vínculo",
   "Autorização complementar para serviço temporário em outro campus, quando aplicável","Transição para a maioridade"]}
 ],
 "orientacoes":[
  "Batismo e GC são elementos transversais. A ausência de GC não impede automaticamente o serviço.",
  "O batismo é requisito para vínculo ministerial formal.",
  "O cadastro de dependente pelo responsável independe de Trilha individual prévia. Aplicam-se os requisitos próprios de serviço ministerial.",
  "Master ou Gestor autorizado pode conceder dispensa da Trilha ou do Gabinete com segundo fator e justificativa. O Termo de Compromisso é obrigatório.",
  "A dispensa do Gabinete vale até realização ou revogação, com lembretes a cada 30 dias. Com o Gabinete pendente, a revogação impede serviço e novas escalas e preserva os vínculos.",
  "Uma etapa dispensada permanece distinta de uma etapa realizada."
 ]
}
$jornada$::jsonb from processo;

create function public.edicao_processo_institucional(alvo uuid) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not genesis_private.permite('gestao', null) then
    raise exception 'Edição institucional indisponível' using errcode = '42501';
  end if;
  return (
    select jsonb_build_object('versao',v.versao,'edicao',v.edicao,'estado',v.estado,'conteudo',v.conteudo,
      'tem_responsavel',p.responsavel_usuario_id is not null)
    from genesis_private.versoes_processo v join genesis_private.processos_institucionais p using (processo_id) where v.processo_id = alvo and v.estado in ('minuta','em_aprovacao')
  );
end;
$$;

create function public.salvar_processo_institucional(
  op uuid, alvo uuid, versao_base integer, edicao_base integer, conteudo_novo jsonb, acao text
) returns uuid
language plpgsql security definer set search_path = ''
as $$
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
        or (caminho - array['nome','etapas']) <> '{}'::jsonb then
        raise exception 'Cada caminho precisa de nome e etapas' using errcode = '22023';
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
$$;

revoke all on function public.edicao_processo_institucional(uuid),
  public.salvar_processo_institucional(uuid,uuid,integer,integer,jsonb,text) from public, anon, authenticated, service_role;
grant execute on function public.edicao_processo_institucional(uuid),
  public.salvar_processo_institucional(uuid,uuid,integer,integer,jsonb,text) to authenticated;
