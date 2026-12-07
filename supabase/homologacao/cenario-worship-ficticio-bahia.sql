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
