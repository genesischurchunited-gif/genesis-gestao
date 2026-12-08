-- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207 · requisitos simulados das fichas fictícias, escala com ficha única em dupla função,
-- recusa de pessoa real, Termo fictício inaceitável e exclusão seletiva. Usa o cenário oficial já populado. ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
create temp table antes as select (select count(*) from public.pessoas) pessoas, (select count(*) from genesis_private.aceites_lgpd) aceites,
  (select count(*) from genesis_private.trilha_excecoes) excecoes, (select count(*) from genesis_private.termos_lgpd) termos,
  (select count(*) from genesis_private.registros_ficticios) marcas,
  (select count(*) from public.pessoas p where not genesis_private.registro_ficticio('public.pessoas',p.pessoa_id)) reais;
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

-- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207, item 1 · requisitos A05 §20 simulados SOMENTE para as nove fichas fictícias do
-- cenário oficial (worship-bahia-20261206), no marcador único genesis_private.registros_ficticios. Somente Homologa Bahia.
-- Termo do Genesiano: versão fictícia NUNCA publicada (publicado_em nulo): não é oferecida nem aceitável por ninguém
-- (trilha_minha e trilha_termo_assinar exigem termo publicado). Trilha e Gabinete: excepcionalidade fictícia marcada, porque o
-- currículo da Trilha não existe no Homologa e o Gabinete realizado exige pastor real. Nenhuma pessoa real é tocada.
-- Repetível: chaves únicas no marcador. Reversão: excluir-registros-ficticios.sql (inclui estas tabelas).
do $requisitos$
declare
  c constant text:='worship-bahia-20261206';
  b uuid; operador uuid; termo uuid; p uuid; v uuid; r record;
begin
  select campus_id into strict b from public.campus where codigo='bahia' and ativo;
  select registro_id into strict operador from genesis_private.registros_ficticios where cenario=c and chave='operador';
  if (select count(*) from genesis_private.registros_ficticios where cenario=c and tabela='public.pessoas')<>9 then
    raise exception 'Cenário oficial incompleto: rode cenario-worship-ficticio-bahia.sql antes.';
  end if;

  select registro_id into termo from genesis_private.registros_ficticios where cenario=c and chave='termo:genesiano';
  if termo is null then
    insert into genesis_private.termos_lgpd(versao,idioma,conteudo,finalidade,publicado_em)
      values('ficticio-'||c,'pt','TERMO FICTÍCIO DE HOMOLOGAÇÃO (TESTE). Sem validade institucional. Nunca publicar.','genesiano',null)
      returning termo_id into termo;
    insert into genesis_private.registros_ficticios values('genesis_private.termos_lgpd',termo,c,'termo:genesiano');
  end if;

  for r in select registro_id pessoa, chave from genesis_private.registros_ficticios where cenario=c and tabela='public.pessoas' loop
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave||':termo') then
      insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_por_usuario_id)
        values(r.pessoa,termo,r.pessoa,'propria_pessoa','digital',now(),operador) returning aceite_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.aceites_lgpd',v,c,r.chave||':termo');
    end if;
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave||':trilha') then
      insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por)
        values(b,r.pessoa,'trilha','Simulação fictícia do piloto Worship (DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207).',operador) returning excecao_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.trilha_excecoes',v,c,r.chave||':trilha');
    end if;
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave||':gabinete') then
      insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por)
        values(b,r.pessoa,'gabinete','Simulação fictícia do piloto Worship (DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207).',operador) returning excecao_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.trilha_excecoes',v,c,r.chave||':gabinete');
    end if;
  end loop;
end
$requisitos$;

-- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207, item 1 · requisitos A05 §20 simulados SOMENTE para as nove fichas fictícias do
-- cenário oficial (worship-bahia-20261206), no marcador único genesis_private.registros_ficticios. Somente Homologa Bahia.
-- Termo do Genesiano: versão fictícia NUNCA publicada (publicado_em nulo): não é oferecida nem aceitável por ninguém
-- (trilha_minha e trilha_termo_assinar exigem termo publicado). Trilha e Gabinete: excepcionalidade fictícia marcada, porque o
-- currículo da Trilha não existe no Homologa e o Gabinete realizado exige pastor real. Nenhuma pessoa real é tocada.
-- Repetível: chaves únicas no marcador. Reversão: excluir-registros-ficticios.sql (inclui estas tabelas).
do $requisitos$
declare
  c constant text:='worship-bahia-20261206';
  b uuid; operador uuid; termo uuid; p uuid; v uuid; r record;
begin
  select campus_id into strict b from public.campus where codigo='bahia' and ativo;
  select registro_id into strict operador from genesis_private.registros_ficticios where cenario=c and chave='operador';
  if (select count(*) from genesis_private.registros_ficticios where cenario=c and tabela='public.pessoas')<>9 then
    raise exception 'Cenário oficial incompleto: rode cenario-worship-ficticio-bahia.sql antes.';
  end if;

  select registro_id into termo from genesis_private.registros_ficticios where cenario=c and chave='termo:genesiano';
  if termo is null then
    insert into genesis_private.termos_lgpd(versao,idioma,conteudo,finalidade,publicado_em)
      values('ficticio-'||c,'pt','TERMO FICTÍCIO DE HOMOLOGAÇÃO (TESTE). Sem validade institucional. Nunca publicar.','genesiano',null)
      returning termo_id into termo;
    insert into genesis_private.registros_ficticios values('genesis_private.termos_lgpd',termo,c,'termo:genesiano');
  end if;

  for r in select registro_id pessoa, chave from genesis_private.registros_ficticios where cenario=c and tabela='public.pessoas' loop
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave||':termo') then
      insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_por_usuario_id)
        values(r.pessoa,termo,r.pessoa,'propria_pessoa','digital',now(),operador) returning aceite_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.aceites_lgpd',v,c,r.chave||':termo');
    end if;
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave||':trilha') then
      insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por)
        values(b,r.pessoa,'trilha','Simulação fictícia do piloto Worship (DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207).',operador) returning excecao_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.trilha_excecoes',v,c,r.chave||':trilha');
    end if;
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave||':gabinete') then
      insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por)
        values(b,r.pessoa,'gabinete','Simulação fictícia do piloto Worship (DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207).',operador) returning excecao_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.trilha_excecoes',v,c,r.chave||':gabinete');
    end if;
  end loop;
end
$requisitos$;

do $test$
declare c constant text:='worship-bahia-20261206'; a record; b uuid; fuso text; dia date; vocal uuid; instr uuid; tipo uuid; oc uuid;
  conta uuid:=gen_random_uuid(); sessao uuid:=gen_random_uuid(); lider uuid; us uuid; pedro uuid; f_voz uuid; f_bat uuid; termo uuid;
  real_p uuid; claims text; d1 uuid; d2 uuid; req jsonb; ok boolean; msg text;
begin
  select * into a from antes;
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  dia:=(statement_timestamp() at time zone fuso)::date+1;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal';
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental';
  select registro_id into strict pedro from genesis_private.registros_ficticios where cenario=c and chave='pessoa:Pedro Teste';
  select registro_id into strict f_voz from genesis_private.registros_ficticios where cenario=c and chave='funcao:Vocal (TESTE)';
  select registro_id into strict f_bat from genesis_private.registros_ficticios where cenario=c and chave='funcao:Bateria (TESTE)';
  select registro_id into strict termo from genesis_private.registros_ficticios where cenario=c and chave='termo:genesiano';
  -- Idempotência: duas execuções = 1 termo, 9 aceites, 18 excepcionalidades; nada para pessoa real.
  assert (select count(*) from genesis_private.termos_lgpd where versao='ficticio-'||c)=1, 'um termo';
  assert (select count(*) from genesis_private.registros_ficticios where cenario=c and chave like '%:termo')=9, 'nove aceites marcados';
  assert (select count(*) from genesis_private.registros_ficticios where cenario=c and (chave like '%:trilha' or chave like '%:gabinete'))=18, 'dezoito excepcionalidades marcadas';
  assert not exists(select 1 from genesis_private.aceites_lgpd x where x.termo_id=termo and not genesis_private.registro_ficticio('public.pessoas',x.pessoa_id)), 'termo fictício só nas fichas';
  assert not exists(select 1 from genesis_private.trilha_excecoes x where not genesis_private.registro_ficticio('public.pessoas',x.pessoa_id)
    and genesis_private.registro_ficticio('genesis_private.trilha_excecoes',x.excecao_id)), 'nenhuma exceção fictícia em real';
  assert (select publicado_em from genesis_private.termos_lgpd where termo_id=termo) is null, 'termo nunca publicado';
  assert (select count(*) from public.pessoas p where not genesis_private.registro_ficticio('public.pessoas',p.pessoa_id))=a.reais, 'reais intactos';
  -- Líder temporário de teste (só nesta transação) e culto fictício.
  insert into auth.users(id,email,email_confirmed_at) values(conta,'lt-'||conta||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values(sessao,conta);
  insert into public.pessoas(nome) values('Líder temporário de teste') returning pessoa_id into lider;
  insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,lider) returning usuario_id into us;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(lider,b,now()-interval '30 days');
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia) values(lider,'genesiano',us,b,1);
  -- Isolamento: o Homologa pode ter liderança principal real vigente; encerrada só nesta transação (ROLLBACK desfaz).
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp() where campus_id=b and componente_id in (vocal,instr) and fim_em is null;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values(b,vocal,lider,us,'principal'),(b,instr,lider,us,'principal');
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Tipo fictício desbloqueio') returning tipo_id into tipo;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,estado,visibilidade,autor)
    values(b,tipo,'Culto fictício desbloqueio','','presencial',dia+time '19:00',dia+time '21:00',fuso,'unica','confirmada','campus',us);
  select p.pessoa_id into real_p from public.pessoas p where not genesis_private.registro_ficticio('public.pessoas',p.pessoa_id) and p.pessoa_id<>lider limit 1;
  claims:=jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims,true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select (x->>'id')::uuid into strict oc from jsonb_array_elements(public.agenda_consultar(b,dia,dia)->'ocorrencias') x where x->>'titulo'='Culto fictício desbloqueio';
  -- Requisitos das fichas pelas regras normais.
  req:=public.servir_requisitos(b,pedro,vocal);
  assert not exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'estado' not in ('atendido','dispensado','nao_aplicavel','alerta')), 'Pedro elegível: '||req;
  -- Ficha única em dupla função no mesmo culto.
  d1:=public.escala_designar(gen_random_uuid(),b,oc,dia,vocal,f_voz,pedro);
  d2:=public.escala_designar(gen_random_uuid(),b,oc,dia,instr,f_bat,pedro);
  assert d1<>d2, 'duas designações';
  -- Negativo: pessoa real sem vínculo/requisitos não é designada.
  ok:=false; begin perform public.escala_designar(gen_random_uuid(),b,oc,dia,vocal,f_voz,real_p); exception when others then ok:=true; msg:=sqlerrm; end;
  assert ok, 'pessoa real recusada';
  -- Negativo: Termo fictício não pode ser assinado.
  ok:=false; begin perform public.trilha_termo_assinar(gen_random_uuid(),termo); exception when others then ok:=true; end;
  assert ok, 'termo fictício inaceitável';
  execute 'reset role';
  assert (select count(*) from genesis_private.escala_designacoes where pessoa_id=pedro and ocorrencia_id=oc and removida_em is null)=2, 'Pedro no Vocal e na Bateria';
  -- Derivados criados pela IA ficam marcados.
  insert into genesis_private.registros_ficticios values('genesis_private.escala_designacoes',d1,c,'teste:designacao:1'),('genesis_private.escala_designacoes',d2,c,'teste:designacao:2');
  raise notice 'recusa real: %', msg;
end $test$;
-- Exclusão seletiva oficial (com as tabelas de requisitos e designações).
-- DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206 · exclusão seletiva dos registros marcados TESTE/FICTÍCIO de um cenário.
-- Serve de reversão do cenário e de ensaio da migração seletiva (o que está marcado não é levado). Somente Homologa.
-- Antes de apagar, verifica derivados não marcados (ex.: escalas, ensaios, auditoria criados na vistoria com fichas fictícias):
-- se houver, ABORTA e lista; nada real é tocado. Ajuste o cenário na linha abaixo.
do $excluir$
declare
  c constant text:='worship-bahia-20261206';
  ordem constant text[]:=array['genesis_private.escala_designacoes','genesis_private.ministerio_liderancas','genesis_private.atribuicoes_acesso',
    'genesis_private.ministerio_vinculo_funcoes','genesis_private.ministerio_vinculos','genesis_private.comunicacao_equipe',
    'genesis_private.funcoes_ministeriais','genesis_private.trilha_excecoes','genesis_private.aceites_lgpd','genesis_private.termos_lgpd',
    'genesis_private.cadastro_pessoal','genesis_private.batismos','genesis_private.historico_situacao_eclesiastica',
    'genesis_private.vinculos_pessoa_campus','genesis_private.usuarios','public.pessoas','auth.users'];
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
  assert (select count(*) from public.pessoas p where not genesis_private.registro_ficticio('public.pessoas',p.pessoa_id))>=a.reais, 'reais preservados';
  assert not exists(select 1 from genesis_private.registros_ficticios where cenario='worship-bahia-20261206'), 'marcas removidas';
  assert (select count(*) from genesis_private.aceites_lgpd)=a.aceites and (select count(*) from genesis_private.trilha_excecoes)=a.excecoes, 'aceites e exceções voltam ao total';
  assert not exists(select 1 from genesis_private.termos_lgpd where versao='ficticio-worship-bahia-20261206'), 'termo removido';
  assert not exists(select 1 from public.pessoas where nome in ('Mariana Teste','Pedro Teste','Ana Teste','Bia Teste','Lucas Teste','Ed Teste','Clara Teste','Davi Teste','Joana Teste')), 'fichas removidas';
end $test2$;
rollback;
select 'piloto_worship_desbloqueio OK' resultado;
