-- Cenário TESTE/FICTÍCIO (DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO): criação, repetição sem duplicar, marca, escopo e exclusão seletiva. ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
create temp table antes as select (select count(*) from public.pessoas) pessoas, (select count(*) from genesis_private.ministerio_vinculos) vinc, (select count(*) from genesis_private.funcoes_ministeriais) func, (select count(*) from genesis_private.usuarios) us, (select count(*) from genesis_private.comunicacao_equipe) com;
-- DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206 · cenário TESTE/FICTÍCIO do Worship, somente Homologa Bahia
-- (Supabase de homologação parpcubvauslnoxszdis). Repetível: cada registro tem chave única em registros_ficticios;
-- uma segunda execução não duplica nada. Sem contatos, e-mails, contas de acesso, termos ou envio externo.
-- Equipe 5+5, nove fichas: Pedro Teste é a mesma ficha no Vocal e na bateria (Instrumental).
-- Mariana Teste: Vocal e líder fictícia de Comunicação (comunicacao_equipe, só Bahia; sem Gestão/Master).
-- Não cria Termo do Genesiano nem excepcionalidades de Trilha/Gabinete: as fichas não ficam elegíveis à escala (A05 §20).
do $cenario$
declare
  c constant text:='worship-bahia-20261206';
  b uuid; vocal uuid; instr uuid; operador uuid; p uuid; f uuid; v uuid; k text; nome text; funcao text; comp uuid; r record;
  fichas constant text[]:=array['Mariana Teste','Pedro Teste','Ana Teste','Bia Teste','Lucas Teste','Ed Teste','Clara Teste','Davi Teste','Joana Teste'];
begin
  select campus_id into strict b from public.campus where codigo='bahia' and ativo;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal' and ativo;
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental' and ativo;

  -- Operador sintético do cenário: sem conta, sem ficha, inativo (não entra no sistema). Autor dos registros fictícios.
  select registro_id into operador from genesis_private.registros_ficticios where cenario=c and chave='operador';
  if operador is null then
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(null,false,null) returning usuario_id into operador;
    insert into genesis_private.registros_ficticios(tabela,registro_id,cenario,chave) values('genesis_private.usuarios',operador,c,'operador');
  end if;

  foreach nome in array fichas loop
    k:='pessoa:'||nome;
    select registro_id into p from genesis_private.registros_ficticios where cenario=c and chave=k;
    if p is null then
      insert into public.pessoas(nome) values(nome) returning pessoa_id into p;
      insert into genesis_private.registros_ficticios(tabela,registro_id,cenario,chave) values('public.pessoas',p,c,k);
      insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(p,b,now()-interval '30 days') returning vinculo_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.vinculos_pessoa_campus',v,c,k||':campus');
      insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
        values(p,'genesiano',operador,b,1) returning historico_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.historico_situacao_eclesiastica',v,c,k||':situacao');
      insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
        values(p,'2010-01-01','Igreja fictícia (TESTE)','imersao',operador,b) returning batismo_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.batismos',v,c,k||':batismo');
      insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por) values(p,'1990-01-01',operador);
      insert into genesis_private.registros_ficticios values('genesis_private.cadastro_pessoal',p,c,k||':cadastro');
    end if;
  end loop;

  -- Funções de catálogo fictícias, identificadas pelo nome e pela marca.
  for r in select * from (values (vocal,'Vocal (TESTE)'),(instr,'Bateria (TESTE)'),(instr,'Teclado (TESTE)'),(instr,'Violão (TESTE)'),(instr,'Baixo (TESTE)')) t(comp,nome) loop
    k:='funcao:'||r.nome;
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=k) then
      insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(r.comp,r.nome) returning funcao_id into f;
      insert into genesis_private.registros_ficticios values('genesis_private.funcoes_ministeriais',f,c,k);
    end if;
  end loop;

  -- Vínculos e funções: 5 Vocal + 5 Instrumental, Pedro nos dois (mesma ficha).
  for r in select * from (values
      ('Mariana Teste','V','Vocal (TESTE)'),('Pedro Teste','V','Vocal (TESTE)'),('Ana Teste','V','Vocal (TESTE)'),
      ('Bia Teste','V','Vocal (TESTE)'),('Lucas Teste','V','Vocal (TESTE)'),
      ('Ed Teste','I','Bateria (TESTE)'),('Pedro Teste','I','Bateria (TESTE)'),('Clara Teste','I','Teclado (TESTE)'),
      ('Davi Teste','I','Violão (TESTE)'),('Joana Teste','I','Baixo (TESTE)')) t(nome,m,funcao) loop
    comp:=case r.m when 'V' then vocal else instr end;
    k:='vinculo:'||r.m||':'||r.nome;
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=k) then
      select registro_id into strict p from genesis_private.registros_ficticios where cenario=c and chave='pessoa:'||r.nome;
      select registro_id into strict f from genesis_private.registros_ficticios where cenario=c and chave='funcao:'||r.funcao;
      insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
        values(b,comp,p,operador,true,true) returning vinculo_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.ministerio_vinculos',v,c,k);
      insert into genesis_private.ministerio_vinculo_funcoes(vinculo_id,funcao_id,autor) values(v,f,operador) returning atribuicao_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.ministerio_vinculo_funcoes',v,c,k||':funcao');
    end if;
  end loop;

  -- Mariana: líder fictícia de Comunicação, limitada à Bahia.
  if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave='comunicacao:lider:Mariana Teste') then
    select registro_id into strict p from genesis_private.registros_ficticios where cenario=c and chave='pessoa:Mariana Teste';
    insert into genesis_private.comunicacao_equipe(campus_id,pessoa_id,papel) values(b,p,'lider') returning id into v;
    insert into genesis_private.registros_ficticios values('genesis_private.comunicacao_equipe',v,c,'comunicacao:lider:Mariana Teste');
  end if;
end
$cenario$;
-- DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206 · cenário TESTE/FICTÍCIO do Worship, somente Homologa Bahia
-- (Supabase de homologação parpcubvauslnoxszdis). Repetível: cada registro tem chave única em registros_ficticios;
-- uma segunda execução não duplica nada. Sem contatos, e-mails, contas de acesso, termos ou envio externo.
-- Equipe 5+5, nove fichas: Pedro Teste é a mesma ficha no Vocal e na bateria (Instrumental).
-- Mariana Teste: Vocal e líder fictícia de Comunicação (comunicacao_equipe, só Bahia; sem Gestão/Master).
-- Não cria Termo do Genesiano nem excepcionalidades de Trilha/Gabinete: as fichas não ficam elegíveis à escala (A05 §20).
do $cenario$
declare
  c constant text:='worship-bahia-20261206';
  b uuid; vocal uuid; instr uuid; operador uuid; p uuid; f uuid; v uuid; k text; nome text; funcao text; comp uuid; r record;
  fichas constant text[]:=array['Mariana Teste','Pedro Teste','Ana Teste','Bia Teste','Lucas Teste','Ed Teste','Clara Teste','Davi Teste','Joana Teste'];
begin
  select campus_id into strict b from public.campus where codigo='bahia' and ativo;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal' and ativo;
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental' and ativo;

  -- Operador sintético do cenário: sem conta, sem ficha, inativo (não entra no sistema). Autor dos registros fictícios.
  select registro_id into operador from genesis_private.registros_ficticios where cenario=c and chave='operador';
  if operador is null then
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(null,false,null) returning usuario_id into operador;
    insert into genesis_private.registros_ficticios(tabela,registro_id,cenario,chave) values('genesis_private.usuarios',operador,c,'operador');
  end if;

  foreach nome in array fichas loop
    k:='pessoa:'||nome;
    select registro_id into p from genesis_private.registros_ficticios where cenario=c and chave=k;
    if p is null then
      insert into public.pessoas(nome) values(nome) returning pessoa_id into p;
      insert into genesis_private.registros_ficticios(tabela,registro_id,cenario,chave) values('public.pessoas',p,c,k);
      insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(p,b,now()-interval '30 days') returning vinculo_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.vinculos_pessoa_campus',v,c,k||':campus');
      insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
        values(p,'genesiano',operador,b,1) returning historico_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.historico_situacao_eclesiastica',v,c,k||':situacao');
      insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
        values(p,'2010-01-01','Igreja fictícia (TESTE)','imersao',operador,b) returning batismo_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.batismos',v,c,k||':batismo');
      insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por) values(p,'1990-01-01',operador);
      insert into genesis_private.registros_ficticios values('genesis_private.cadastro_pessoal',p,c,k||':cadastro');
    end if;
  end loop;

  -- Funções de catálogo fictícias, identificadas pelo nome e pela marca.
  for r in select * from (values (vocal,'Vocal (TESTE)'),(instr,'Bateria (TESTE)'),(instr,'Teclado (TESTE)'),(instr,'Violão (TESTE)'),(instr,'Baixo (TESTE)')) t(comp,nome) loop
    k:='funcao:'||r.nome;
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=k) then
      insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(r.comp,r.nome) returning funcao_id into f;
      insert into genesis_private.registros_ficticios values('genesis_private.funcoes_ministeriais',f,c,k);
    end if;
  end loop;

  -- Vínculos e funções: 5 Vocal + 5 Instrumental, Pedro nos dois (mesma ficha).
  for r in select * from (values
      ('Mariana Teste','V','Vocal (TESTE)'),('Pedro Teste','V','Vocal (TESTE)'),('Ana Teste','V','Vocal (TESTE)'),
      ('Bia Teste','V','Vocal (TESTE)'),('Lucas Teste','V','Vocal (TESTE)'),
      ('Ed Teste','I','Bateria (TESTE)'),('Pedro Teste','I','Bateria (TESTE)'),('Clara Teste','I','Teclado (TESTE)'),
      ('Davi Teste','I','Violão (TESTE)'),('Joana Teste','I','Baixo (TESTE)')) t(nome,m,funcao) loop
    comp:=case r.m when 'V' then vocal else instr end;
    k:='vinculo:'||r.m||':'||r.nome;
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=k) then
      select registro_id into strict p from genesis_private.registros_ficticios where cenario=c and chave='pessoa:'||r.nome;
      select registro_id into strict f from genesis_private.registros_ficticios where cenario=c and chave='funcao:'||r.funcao;
      insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
        values(b,comp,p,operador,true,true) returning vinculo_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.ministerio_vinculos',v,c,k);
      insert into genesis_private.ministerio_vinculo_funcoes(vinculo_id,funcao_id,autor) values(v,f,operador) returning atribuicao_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.ministerio_vinculo_funcoes',v,c,k||':funcao');
    end if;
  end loop;

  -- Mariana: líder fictícia de Comunicação, limitada à Bahia.
  if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave='comunicacao:lider:Mariana Teste') then
    select registro_id into strict p from genesis_private.registros_ficticios where cenario=c and chave='pessoa:Mariana Teste';
    insert into genesis_private.comunicacao_equipe(campus_id,pessoa_id,papel) values(b,p,'lider') returning id into v;
    insert into genesis_private.registros_ficticios values('genesis_private.comunicacao_equipe',v,c,'comunicacao:lider:Mariana Teste');
  end if;
end
$cenario$;
do $test$
declare c constant text:='worship-bahia-20261206'; b uuid; rio uuid; vocal uuid; instr uuid; pedro uuid; mariana uuid; a record;
  conta uuid:=gen_random_uuid(); sessao uuid:=gen_random_uuid(); ids uuid[]; ok boolean;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into rio from public.campus where codigo<>'bahia' and ativo limit 1;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal';
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental';
  select * into a from antes;
  -- Repetição não duplica: 9 fichas, 10 vínculos, 5 funções, 1 operador, 1 liderança de Comunicação.
  assert (select count(*) from public.pessoas)=a.pessoas+9, 'nove fichas distintas';
  assert (select count(*) from genesis_private.ministerio_vinculos)=a.vinc+10, '5+5 vínculos';
  assert (select count(*) from genesis_private.funcoes_ministeriais)=a.func+5, 'cinco funções';
  assert (select count(*) from genesis_private.usuarios)=a.us+1, 'um operador';
  assert (select count(*) from genesis_private.comunicacao_equipe)=a.com+1, 'uma liderança Comunicação';
  assert (select count(*) from genesis_private.registros_ficticios where cenario=c)=9*5+1+5+20+1, 'todos marcados';
  -- Pedro: mesma ficha no Vocal e na bateria.
  select registro_id into strict pedro from genesis_private.registros_ficticios where cenario=c and chave='pessoa:Pedro Teste';
  assert (select count(distinct componente_id) from genesis_private.ministerio_vinculos where pessoa_id=pedro and fim_em is null)=2, 'Pedro nos dois';
  assert exists(select 1 from genesis_private.ministerio_vinculo_funcoes f join genesis_private.ministerio_vinculos v using(vinculo_id)
    join genesis_private.funcoes_ministeriais fm using(funcao_id) where v.pessoa_id=pedro and v.componente_id=instr and fm.nome='Bateria (TESTE)'), 'Pedro bateria';
  assert (select count(*) from genesis_private.ministerio_vinculos v where v.componente_id=vocal and v.fim_em is null
    and genesis_private.registro_ficticio('public.pessoas',v.pessoa_id))=5, 'Vocal 5';
  assert (select count(*) from genesis_private.ministerio_vinculos v where v.componente_id=instr and v.fim_em is null
    and genesis_private.registro_ficticio('public.pessoas',v.pessoa_id))=5, 'Instrumental 5';
  -- Mariana: líder de Comunicação só na Bahia; genesiana; sem atribuição de acesso/Gestão.
  select registro_id into strict mariana from genesis_private.registros_ficticios where cenario=c and chave='pessoa:Mariana Teste';
  assert genesis_private.comunicacao_papel(b,mariana)='lider', 'Mariana líder Comunicação Bahia';
  assert rio is null or genesis_private.comunicacao_papel(rio,mariana) is null, 'nada em outro campus';
  assert not exists(select 1 from genesis_private.atribuicoes_acesso aa join genesis_private.usuarios u using(usuario_id) where u.pessoa_id=mariana), 'sem Gestão/Master';
  assert genesis_private.gc_genesiano(pedro,b), 'genesiano Bahia';
  -- Operador sintético inativo e sem conta.
  assert not exists(select 1 from genesis_private.usuarios u join genesis_private.registros_ficticios r on r.registro_id=u.usuario_id and r.chave='operador'
    where u.ativo or u.auth_user_id is not null or u.pessoa_id is not null), 'operador inerte';
  -- Nenhum contato pessoal nas fichas.
  assert not exists(select 1 from genesis_private.cadastro_pessoal cp join genesis_private.registros_ficticios r on r.registro_id=cp.pessoa_id and r.tabela='public.pessoas'
    where r.cenario=c and coalesce(cp.email_contato,cp.whatsapp,cp.telefone_alternativo,cp.instagram,cp.endereco) is not null), 'sem contatos';
  -- Marca visível: RPC só autenticada, só o campus.
  insert into auth.users(id,email,email_confirmed_at) values(conta,'rf-'||conta||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values(sessao,conta);
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text,true);
  ids:=public.pessoas_ficticias(b); assert cardinality(ids)=9 and pedro=any(ids), 'nove marcadas na Bahia';
  if rio is not null then assert cardinality(public.pessoas_ficticias(rio))=0, 'nenhuma em outro campus'; end if;
  ok:=false; begin perform 1 from genesis_private.registros_ficticios; exception when insufficient_privilege then ok:=true; end; assert ok, 'tabela privada';
  execute 'reset role';
  assert not has_function_privilege('anon','public.pessoas_ficticias(uuid)','execute'), 'anon sem RPC';
  assert not has_function_privilege('authenticated','genesis_private.registro_ficticio(text,uuid)','execute'), 'auxiliar privado';
  raise notice 'Cenário fictício: criação e marca OK';
end $test$;
-- DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206 · exclusão seletiva dos registros marcados TESTE/FICTÍCIO de um cenário.
-- Serve de reversão do cenário e de ensaio da migração seletiva (o que está marcado não é levado). Somente Homologa.
-- Antes de apagar, verifica derivados não marcados (ex.: escalas, ensaios, auditoria criados na vistoria com fichas fictícias):
-- se houver, ABORTA e lista; nada real é tocado. Ajuste o cenário na linha abaixo.
do $excluir$
declare
  c constant text:='worship-bahia-20261206';
  ordem constant text[]:=array['genesis_private.ministerio_vinculo_funcoes','genesis_private.ministerio_vinculos','genesis_private.comunicacao_equipe',
    'genesis_private.funcoes_ministeriais','genesis_private.cadastro_pessoal','genesis_private.batismos','genesis_private.historico_situacao_eclesiastica',
    'genesis_private.vinculos_pessoa_campus','public.pessoas','genesis_private.usuarios'];
  t text; chave_pk text; n bigint; total bigint:=0;
begin
  if exists(select 1 from genesis_private.registros_ficticios where cenario=c and tabela<>all(ordem)) then
    raise exception 'Cenário % tem tabela marcada fora da ordem conhecida; revise antes de excluir.', c;
  end if;
  foreach t in array ordem loop
    select a.attname into chave_pk from pg_index i join pg_attribute a on a.attrelid=i.indrelid and a.attnum=i.indkey[0]
      where i.indrelid=t::regclass and i.indisprimary;
    execute format('delete from %s x using genesis_private.registros_ficticios r where r.cenario=$1 and r.tabela=$2 and x.%I=r.registro_id', t, chave_pk)
      using c, t;
    get diagnostics n=row_count; total:=total+n;
    raise notice '% : % registro(s) fictício(s) excluído(s)', t, n;
  end loop;
  delete from genesis_private.registros_ficticios where cenario=c;
  raise notice 'Cenário %: % registro(s) excluído(s); marcas removidas.', c, total;
exception when foreign_key_violation then
  raise exception 'Derivado não marcado referencia registro fictício (%). Nada foi excluído; marque ou trate o derivado antes.', sqlerrm;
end
$excluir$;
do $test2$ declare a record; begin select * into a from antes;
  assert (select count(*) from public.pessoas)=a.pessoas and (select count(*) from genesis_private.ministerio_vinculos)=a.vinc
    and (select count(*) from genesis_private.funcoes_ministeriais)=a.func and (select count(*) from genesis_private.usuarios)=a.us
    and (select count(*) from genesis_private.comunicacao_equipe)=a.com, 'exclusão seletiva volta aos totais reais';
  assert not exists(select 1 from genesis_private.registros_ficticios), 'marcas removidas';
  raise notice 'Exclusão seletiva: totais reais preservados OK';
end $test2$;
rollback;
select 'registros_ficticios_cenario OK' resultado;
