-- Piloto Worship · cenário fictício marcado (DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206). Somente homologação.
-- Marcador estruturado: genesis_private.dados_ficticios registra cada linha semeada (cenário, tabela, chave estável, id).
-- genesis_private.pessoa_ficticia(id) serve a filtros e exclusões; dados_ficticios_derivados lista o que o uso criar depois
-- (designações, vínculos, funções, permutas, Comunicação, frequência de ensaio) para pessoas fictícias. A aplicação é idempotente
-- pelas chaves; a remoção apaga só o que está registrado e os derivados dessas pessoas. Nenhum registro humano existente é marcado.
-- Sem conta de acesso: as pessoas não têm usuário; um operador técnico sem login (auth_user_id nulo) assina a autoria.

create table genesis_private.dados_ficticios (
  cenario text not null check (cenario ~ '^[a-z0-9_]+$'),
  tabela text not null,
  chave text not null,
  registro_id uuid not null,
  criado_em timestamptz not null default now(),
  primary key (cenario, tabela, chave),
  unique (tabela, registro_id)
);
alter table genesis_private.dados_ficticios enable row level security;
revoke all on genesis_private.dados_ficticios from public, anon, authenticated;
comment on table genesis_private.dados_ficticios is 'Marcador estruturado TESTE/FICTÍCIO: toda linha semeada por cenário de teste. Base para filtros, exclusões e remoção.';

create function genesis_private.pessoa_ficticia(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select p is not null and exists(select 1 from genesis_private.dados_ficticios d where d.tabela='pessoas' and d.registro_id=p)
$$;
revoke all on function genesis_private.pessoa_ficticia(uuid) from public, anon, authenticated;

create view genesis_private.dados_ficticios_derivados with (security_invoker=true) as
  select 'escala_designacoes'::text tabela, e.designacao_id registro_id, e.pessoa_id, e.campus_id from genesis_private.escala_designacoes e where genesis_private.pessoa_ficticia(e.pessoa_id)
  union all select 'ministerio_vinculos', v.vinculo_id, v.pessoa_id, v.campus_id from genesis_private.ministerio_vinculos v where genesis_private.pessoa_ficticia(v.pessoa_id)
  union all select 'ministerio_vinculo_funcoes', f.atribuicao_id, v.pessoa_id, v.campus_id from genesis_private.ministerio_vinculo_funcoes f join genesis_private.ministerio_vinculos v using(vinculo_id) where genesis_private.pessoa_ficticia(v.pessoa_id)
  union all select 'ministerio_liderancas', l.designacao_id, l.pessoa_id, l.campus_id from genesis_private.ministerio_liderancas l where genesis_private.pessoa_ficticia(l.pessoa_id)
  union all select 'comunicacao_equipe', e.id, e.pessoa_id, e.campus_id from genesis_private.comunicacao_equipe e where genesis_private.pessoa_ficticia(e.pessoa_id)
  union all select 'escala_permutas', x.permuta_id, x.solicitante, null::uuid from genesis_private.escala_permutas x where genesis_private.pessoa_ficticia(x.solicitante) or genesis_private.pessoa_ficticia(x.destinatario)
  union all select 'ensaio_frequencia', q.ensaio_id, q.pessoa_id, e.campus_id from genesis_private.ensaio_frequencia q join genesis_private.ensaios e using(ensaio_id) where genesis_private.pessoa_ficticia(q.pessoa_id);
revoke all on genesis_private.dados_ficticios_derivados from public, anon, authenticated;

create function genesis_private.cenario_worship_bahia_aplicar() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  c constant text:='worship_bahia';
  campus uuid; vocal uuid; instr uuid; op uuid; op_pessoa uuid; termo uuid; antes int; id uuid; v uuid; f uuid;
  pessoa record; atrib record;
begin
  select x.campus_id into campus from public.campus x where x.codigo='bahia';
  select x.componente_id into vocal from public.componentes_institucionais x where x.codigo='worship_vocal';
  select x.componente_id into instr from public.componentes_institucionais x where x.codigo='worship_instrumental';
  if campus is null or vocal is null or instr is null then raise exception 'Catálogo incompleto para o cenário'; end if;
  select count(*) into antes from genesis_private.dados_ficticios where cenario=c;

  -- Operador técnico sem login: autoria das linhas semeadas.
  select registro_id into op_pessoa from genesis_private.dados_ficticios where cenario=c and tabela='pessoas' and chave='operador';
  if op_pessoa is null then
    insert into public.pessoas(nome) values('Operador Técnico do Cenário (TESTE/FICTÍCIO)') returning pessoa_id into op_pessoa;
    insert into genesis_private.dados_ficticios values(c,'pessoas','operador',op_pessoa);
  end if;
  select registro_id into op from genesis_private.dados_ficticios where cenario=c and tabela='usuarios' and chave='operador';
  if op is null then
    insert into genesis_private.usuarios(pessoa_id,auth_user_id,ativo) values(op_pessoa,null,false) returning usuario_id into op;
    insert into genesis_private.dados_ficticios values(c,'usuarios','operador',op);
  end if;

  -- Termo fictício nunca publicado: não é oferecido a ninguém; serve só ao requisito das pessoas fictícias.
  select registro_id into termo from genesis_private.dados_ficticios where cenario=c and tabela='termos_lgpd' and chave='termo';
  if termo is null then
    insert into genesis_private.termos_lgpd(versao,idioma,conteudo,finalidade,publicado_em)
      values('ficticio-worship-bahia','pt','TERMO FICTÍCIO DE HOMOLOGAÇÃO. Sem validade institucional. Não publicar.','genesiano',null)
      returning termo_id into termo;
    insert into genesis_private.dados_ficticios values(c,'termos_lgpd','termo',termo);
  end if;

  -- Funções do protótipo 26 e do nome aprovado "Condutor do Culto"; reaproveita se já existirem no catálogo.
  for atrib in select * from (values (vocal,'Vocal'),(vocal,'Condutor do Culto'),(instr,'Bateria'),(instr,'Teclado'),(instr,'Violão')) t(comp,nome) loop
    select x.funcao_id into f from genesis_private.funcoes_ministeriais x where x.componente_id=atrib.comp and x.nome=atrib.nome and x.ativo limit 1;
    if f is null then
      insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(atrib.comp,atrib.nome) returning funcao_id into f;
      insert into genesis_private.dados_ficticios values(c,'funcoes_ministeriais',atrib.comp||':'||atrib.nome,f) on conflict do nothing;
    end if;
  end loop;

  -- Nove pessoas fictícias, com requisitos de serviço (A05 §20) atendidos por registros fictícios.
  for pessoa in select * from (values ('mariana','Mariana Teste'),('pedro','Pedro Teste'),('ana','Ana Teste'),('bia','Bia Teste'),('lucas','Lucas Teste'),
      ('ed','Ed Teste'),('clara','Clara Teste'),('davi','Davi Teste'),('joana','Joana Teste')) t(chave,nome) loop
    select registro_id into id from genesis_private.dados_ficticios where cenario=c and tabela='pessoas' and chave=pessoa.chave;
    if id is not null then continue; end if;
    insert into public.pessoas(nome) values(pessoa.nome) returning pessoa_id into id;
    insert into genesis_private.dados_ficticios values(c,'pessoas',pessoa.chave,id);
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por) values(id,date '1995-01-01',op);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(id,campus,now()) returning vinculo_id into v;
    insert into genesis_private.dados_ficticios values(c,'vinculos_pessoa_campus',pessoa.chave,v);
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(id,'genesiano',op,campus,1) returning historico_id into v;
    insert into genesis_private.dados_ficticios values(c,'historico_situacao_eclesiastica',pessoa.chave,v);
    insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
      values(id,date '2015-01-01','Igreja Fictícia (TESTE)','imersao',op,campus) returning batismo_id into v;
    insert into genesis_private.dados_ficticios values(c,'batismos',pessoa.chave,v);
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_por_usuario_id)
      values(id,termo,id,'propria_pessoa','digital',now(),op) returning aceite_id into v;
    insert into genesis_private.dados_ficticios values(c,'aceites_lgpd',pessoa.chave,v);
    insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por)
      values(campus,id,'trilha','Cenário fictício TESTE/FICTÍCIO do piloto Worship (homologação).',op) returning excecao_id into v;
    insert into genesis_private.dados_ficticios values(c,'trilha_excecoes',pessoa.chave||':trilha',v);
    insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por)
      values(campus,id,'gabinete','Cenário fictício TESTE/FICTÍCIO do piloto Worship (homologação).',op) returning excecao_id into v;
    insert into genesis_private.dados_ficticios values(c,'trilha_excecoes',pessoa.chave||':gabinete',v);
  end loop;

  -- Vínculos e funções: Vocal (Mariana, Pedro, Ana, Bia, Lucas; Ana também Condutor do Culto) e Instrumental
  -- (Ed e Pedro na Bateria, Clara no Teclado, Davi e Joana no Violão). Pedro é um só registro nos dois ministérios.
  for atrib in select * from (values
      ('mariana',vocal,'Vocal'),('pedro',vocal,'Vocal'),('ana',vocal,'Vocal'),('ana',vocal,'Condutor do Culto'),('bia',vocal,'Vocal'),('lucas',vocal,'Vocal'),
      ('ed',instr,'Bateria'),('pedro',instr,'Bateria'),('clara',instr,'Teclado'),('davi',instr,'Violão'),('joana',instr,'Violão')) t(chave,comp,funcao) loop
    select registro_id into id from genesis_private.dados_ficticios where cenario=c and tabela='pessoas' and chave=atrib.chave;
    select registro_id into v from genesis_private.dados_ficticios where cenario=c and tabela='ministerio_vinculos' and chave=atrib.chave||':'||atrib.comp;
    if v is null then
      insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
        values(campus,atrib.comp,id,op,true,true) returning vinculo_id into v;
      insert into genesis_private.dados_ficticios values(c,'ministerio_vinculos',atrib.chave||':'||atrib.comp,v);
    end if;
    if not exists(select 1 from genesis_private.dados_ficticios where cenario=c and tabela='ministerio_vinculo_funcoes' and chave=atrib.chave||':'||atrib.comp||':'||atrib.funcao) then
      select x.funcao_id into f from genesis_private.funcoes_ministeriais x where x.componente_id=atrib.comp and x.nome=atrib.funcao and x.ativo limit 1;
      insert into genesis_private.ministerio_vinculo_funcoes(vinculo_id,funcao_id,autor) values(v,f,op) returning atribuicao_id into f;
      insert into genesis_private.dados_ficticios values(c,'ministerio_vinculo_funcoes',atrib.chave||':'||atrib.comp||':'||atrib.funcao,f);
    end if;
  end loop;

  -- Mariana: liderança fictícia de Comunicação limitada ao campus, pela equipe de Comunicação existente (A11).
  -- Sem Gestão, sem Master, sem atribuição de acesso e sem conta de login.
  if not exists(select 1 from genesis_private.dados_ficticios where cenario=c and tabela='comunicacao_equipe' and chave='mariana') then
    select registro_id into id from genesis_private.dados_ficticios where cenario=c and tabela='pessoas' and chave='mariana';
    insert into genesis_private.comunicacao_equipe(campus_id,pessoa_id,papel) values(campus,id,'lider') returning comunicacao_equipe.id into v;
    insert into genesis_private.dados_ficticios values(c,'comunicacao_equipe','mariana',v);
  end if;

  return jsonb_build_object('cenario',c,'registros_antes',antes,'registros_depois',(select count(*) from genesis_private.dados_ficticios where cenario=c),
    'pessoas',(select count(*) from genesis_private.dados_ficticios where cenario=c and tabela='pessoas' and chave<>'operador'));
end $$;
revoke all on function genesis_private.cenario_worship_bahia_aplicar() from public, anon, authenticated;

-- Remoção (reversão do cenário): derivados das pessoas fictícias, depois as linhas registradas, em ordem de dependência.
create function genesis_private.cenario_ficticio_remover(c text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare total int:=0; n int; alvos uuid[];
begin
  select coalesce(array_agg(registro_id),'{}') into alvos from genesis_private.dados_ficticios where cenario=c and tabela='pessoas';
  delete from genesis_private.ensaio_frequencia where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.escala_permutas where solicitante=any(alvos) or destinatario=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.disponibilidade_ministerial where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.alertas_internos where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.comunicacao_equipe where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.escala_designacoes where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.ministerio_vinculo_funcoes f using genesis_private.ministerio_vinculos v where v.vinculo_id=f.vinculo_id and v.pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.ministerio_vinculos where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.ministerio_liderancas where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.trilha_excecoes where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.aceites_lgpd where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.batismos where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.historico_situacao_eclesiastica where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.vinculos_pessoa_campus where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.cadastro_pessoal where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.funcoes_ministeriais x using genesis_private.dados_ficticios d where d.cenario=c and d.tabela='funcoes_ministeriais' and d.registro_id=x.funcao_id
    and not exists(select 1 from genesis_private.ministerio_vinculo_funcoes y where y.funcao_id=x.funcao_id)
    and not exists(select 1 from genesis_private.escala_designacoes y where y.funcao_id=x.funcao_id); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.termos_lgpd x using genesis_private.dados_ficticios d where d.cenario=c and d.tabela='termos_lgpd' and d.registro_id=x.termo_id; get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.usuarios x using genesis_private.dados_ficticios d where d.cenario=c and d.tabela='usuarios' and d.registro_id=x.usuario_id; get diagnostics n=row_count; total:=total+n;
  delete from public.pessoas where pessoa_id=any(alvos); get diagnostics n=row_count; total:=total+n;
  delete from genesis_private.dados_ficticios where cenario=c;
  return jsonb_build_object('cenario',c,'linhas_removidas',total);
end $$;
revoke all on function genesis_private.cenario_ficticio_remover(text) from public, anon, authenticated;

select genesis_private.cenario_worship_bahia_aplicar();
