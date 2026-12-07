-- Contas temporárias de teste (DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207 item 3). ROLLBACK. Não lê nenhuma senha.
begin;
set local plpgsql.check_asserts=on;
create temp table antes as select (select count(*) from auth.users) users, (select count(*) from genesis_private.usuarios) us,
  (select count(*) from public.pessoas p where not genesis_private.registro_ficticio('public.pessoas',p.pessoa_id)) reais,
  (select count(*) from genesis_private.eventos_auditoria) aud;
-- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207, itens 2 (fallback fictício) e 3 · contas temporárias de teste do Homologa Bahia.
-- Contas ligadas a fichas fictícias do cenário worship-bahia-20261206. Permissão mínima: nenhuma atribuição de acesso (sem
-- Gestão/Master). Lucas Teste e Ed Teste recebem liderança FICTÍCIA de classe "compartilhada" (escala e ensaio), para que o
-- posto principal fique livre para as lideranças reais; homologar repertório segue exclusivo da liderança principal.
-- Senha gerada no banco, guardada só em genesis_private.contas_teste_credenciais (ler no SQL Editor do painel). Repetível.
do $contas$
declare
  c constant text:='worship-bahia-20261206';
  b uuid; vocal uuid; instr uuid; operador uuid; p uuid; conta uuid; u uuid; v uuid; senha text; email text; r record;
begin
  select campus_id into strict b from public.campus where codigo='bahia' and ativo;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal' and ativo;
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental' and ativo;
  select registro_id into strict operador from genesis_private.registros_ficticios where cenario=c and chave='operador';
  for r in select * from (values
      ('Lucas Teste','lider-vocal','Liderança fictícia compartilhada do Worship Vocal'),
      ('Ed Teste','lider-instrumental','Liderança fictícia compartilhada do Worship Instrumental'),
      ('Pedro Teste','pedro','Integrante Vocal e Bateria (dupla função)'),
      ('Ana Teste','ana','Integrante Vocal'),
      ('Mariana Teste','mariana','Integrante Vocal e líder fictícia de Comunicação')) t(nome,apelido,papel) loop
    if exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave='conta:'||r.apelido) then continue; end if;
    select registro_id into strict p from genesis_private.registros_ficticios where cenario=c and chave='pessoa:'||r.nome;
    conta:=gen_random_uuid();
    email:='teste.'||r.apelido||'@example.com';
    senha:=translate(encode(extensions.gen_random_bytes(15),'base64'),'+/=','KQZ')||'#7a';
    insert into auth.users(instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,
        created_at,updated_at,confirmation_token,recovery_token,email_change_token_new,email_change,email_change_token_current,
        phone_change,phone_change_token,reauthentication_token,is_sso_user,is_anonymous)
      values('00000000-0000-0000-0000-000000000000',conta,'authenticated','authenticated',email,extensions.crypt(senha,extensions.gen_salt('bf')),now(),
        '{"provider":"email","providers":["email"]}','{}',now(),now(),'','','','','','','','',false,false);
    insert into auth.identities(id,provider_id,user_id,identity_data,provider,created_at,updated_at)
      values(gen_random_uuid(),conta::text,conta,jsonb_build_object('sub',conta::text,'email',email,'email_verified',true),'email',now(),now());
    insert into genesis_private.registros_ficticios values('auth.users',conta,c,'conta:'||r.apelido);
    insert into genesis_private.contas_teste_credenciais(auth_user_id,email,papel_teste,senha) values(conta,email,r.papel,senha);
    insert into genesis_private.registros_ficticios values('genesis_private.contas_teste_credenciais',conta,c,'conta:'||r.apelido||':credencial');
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,p) returning usuario_id into u;
    insert into genesis_private.registros_ficticios values('genesis_private.usuarios',u,c,'conta:'||r.apelido||':usuario');
  end loop;
  for r in select * from (values ('Lucas Teste',vocal,'lider:vocal'),('Ed Teste',instr,'lider:instrumental')) t(nome,comp,chave) loop
    if exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave) then continue; end if;
    select registro_id into strict p from genesis_private.registros_ficticios where cenario=c and chave='pessoa:'||r.nome;
    insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values(b,r.comp,p,operador,'compartilhada')
      returning designacao_id into v;
    insert into genesis_private.registros_ficticios values('genesis_private.ministerio_liderancas',v,c,r.chave);
  end loop;
end
$contas$;

-- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207, itens 2 (fallback fictício) e 3 · contas temporárias de teste do Homologa Bahia.
-- Contas ligadas a fichas fictícias do cenário worship-bahia-20261206. Permissão mínima: nenhuma atribuição de acesso (sem
-- Gestão/Master). Lucas Teste e Ed Teste recebem liderança FICTÍCIA de classe "compartilhada" (escala e ensaio), para que o
-- posto principal fique livre para as lideranças reais; homologar repertório segue exclusivo da liderança principal.
-- Senha gerada no banco, guardada só em genesis_private.contas_teste_credenciais (ler no SQL Editor do painel). Repetível.
do $contas$
declare
  c constant text:='worship-bahia-20261206';
  b uuid; vocal uuid; instr uuid; operador uuid; p uuid; conta uuid; u uuid; v uuid; senha text; email text; r record;
begin
  select campus_id into strict b from public.campus where codigo='bahia' and ativo;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal' and ativo;
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental' and ativo;
  select registro_id into strict operador from genesis_private.registros_ficticios where cenario=c and chave='operador';
  for r in select * from (values
      ('Lucas Teste','lider-vocal','Liderança fictícia compartilhada do Worship Vocal'),
      ('Ed Teste','lider-instrumental','Liderança fictícia compartilhada do Worship Instrumental'),
      ('Pedro Teste','pedro','Integrante Vocal e Bateria (dupla função)'),
      ('Ana Teste','ana','Integrante Vocal'),
      ('Mariana Teste','mariana','Integrante Vocal e líder fictícia de Comunicação')) t(nome,apelido,papel) loop
    if exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave='conta:'||r.apelido) then continue; end if;
    select registro_id into strict p from genesis_private.registros_ficticios where cenario=c and chave='pessoa:'||r.nome;
    conta:=gen_random_uuid();
    email:='teste.'||r.apelido||'@example.com';
    senha:=translate(encode(extensions.gen_random_bytes(15),'base64'),'+/=','KQZ')||'#7a';
    insert into auth.users(instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,
        created_at,updated_at,confirmation_token,recovery_token,email_change_token_new,email_change,email_change_token_current,
        phone_change,phone_change_token,reauthentication_token,is_sso_user,is_anonymous)
      values('00000000-0000-0000-0000-000000000000',conta,'authenticated','authenticated',email,extensions.crypt(senha,extensions.gen_salt('bf')),now(),
        '{"provider":"email","providers":["email"]}','{}',now(),now(),'','','','','','','','',false,false);
    insert into auth.identities(id,provider_id,user_id,identity_data,provider,created_at,updated_at)
      values(gen_random_uuid(),conta::text,conta,jsonb_build_object('sub',conta::text,'email',email,'email_verified',true),'email',now(),now());
    insert into genesis_private.registros_ficticios values('auth.users',conta,c,'conta:'||r.apelido);
    insert into genesis_private.contas_teste_credenciais(auth_user_id,email,papel_teste,senha) values(conta,email,r.papel,senha);
    insert into genesis_private.registros_ficticios values('genesis_private.contas_teste_credenciais',conta,c,'conta:'||r.apelido||':credencial');
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,p) returning usuario_id into u;
    insert into genesis_private.registros_ficticios values('genesis_private.usuarios',u,c,'conta:'||r.apelido||':usuario');
  end loop;
  for r in select * from (values ('Lucas Teste',vocal,'lider:vocal'),('Ed Teste',instr,'lider:instrumental')) t(nome,comp,chave) loop
    if exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave) then continue; end if;
    select registro_id into strict p from genesis_private.registros_ficticios where cenario=c and chave='pessoa:'||r.nome;
    insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values(b,r.comp,p,operador,'compartilhada')
      returning designacao_id into v;
    insert into genesis_private.registros_ficticios values('genesis_private.ministerio_liderancas',v,c,r.chave);
  end loop;
end
$contas$;

do $test$
declare c constant text:='worship-bahia-20261206'; a record; b uuid; vocal uuid; instr uuid; lucas uuid; pedro uuid; sessao uuid:=gen_random_uuid();
begin
  select * into a from antes;
  select campus_id into strict b from public.campus where codigo='bahia';
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal';
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental';
  assert (select count(*) from auth.users)=a.users+5 and (select count(*) from genesis_private.usuarios)=a.us+5, 'cinco contas, sem duplicar';
  assert (select count(*) from genesis_private.contas_teste_credenciais k join auth.users x on x.id=k.auth_user_id
    where x.encrypted_password=extensions.crypt(k.senha,x.encrypted_password))=5, 'senhas conferem com o hash';
  assert (select count(*) from auth.identities i join genesis_private.contas_teste_credenciais k on k.auth_user_id=i.user_id where i.provider='email')=5, 'identidades e-mail';
  assert not exists(select 1 from genesis_private.atribuicoes_acesso aa join genesis_private.usuarios u using(usuario_id)
    where genesis_private.registro_ficticio('public.pessoas',u.pessoa_id)), 'sem atribuição de acesso';
  assert (select count(*) from genesis_private.ministerio_liderancas l where genesis_private.registro_ficticio('genesis_private.ministerio_liderancas',l.designacao_id) and l.classe='compartilhada')=2, 'duas lideranças compartilhadas';
  assert not exists(select 1 from genesis_private.ministerio_liderancas l where l.classe='principal' and genesis_private.registro_ficticio('public.pessoas',l.pessoa_id)), 'principal livre para os reais';
  select x.id into strict lucas from auth.users x where x.email='teste.lider-vocal@example.com';
  select x.id into strict pedro from auth.users x where x.email='teste.pedro@example.com';
  insert into auth.sessions(id,user_id) values(sessao,lucas);
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',lucas,'role','authenticated','aal','aal1','session_id',sessao)::text,true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  execute 'reset role';
  assert genesis_private.escala_editor(b,vocal), 'Lucas edita escala do Vocal';
  assert not genesis_private.escala_editor(b,instr), 'Lucas não edita Instrumental';
  assert not genesis_private.repertorio_homologador(b), 'Lucas não homologa repertório';
  sessao:=gen_random_uuid(); insert into auth.sessions(id,user_id) values(sessao,pedro);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',pedro,'role','authenticated','aal','aal1','session_id',sessao)::text,true);
  assert not genesis_private.escala_editor(b,vocal) and not genesis_private.escala_editor(b,instr), 'Pedro sem edição';
  assert (select count(*) from public.pessoas p where not genesis_private.registro_ficticio('public.pessoas',p.pessoa_id))=a.reais, 'reais intactos';
end $test$;
-- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207 item 3 · revogação seletiva das contas temporárias de teste do Homologa.
-- Remove o login (auth.users, identidades e sessões em cascata) e a credencial; desativa o usuário interno e preserva
-- o histórico que ele gerou (auditoria, escalas, ensaios). Só atua em registros marcados no cenário. Repetível.
do $revogar$
declare
  c constant text:='worship-bahia-20261206';
  n_contas bigint; n_usuarios bigint;
begin
  update genesis_private.usuarios u set ativo=false
    from genesis_private.registros_ficticios r
    where r.cenario=c and r.tabela='genesis_private.usuarios' and r.chave like 'conta:%' and u.usuario_id=r.registro_id and u.ativo;
  get diagnostics n_usuarios=row_count;
  delete from auth.users x using genesis_private.registros_ficticios r
    where r.cenario=c and r.tabela='auth.users' and x.id=r.registro_id;
  get diagnostics n_contas=row_count;
  delete from genesis_private.registros_ficticios r where r.cenario=c
    and r.tabela in ('auth.users','genesis_private.contas_teste_credenciais')
    and not exists(select 1 from auth.users x where x.id=r.registro_id);
  raise notice 'Cenário %: % conta(s) revogada(s); % usuário(s) desativado(s); histórico preservado.', c, n_contas, n_usuarios;
end
$revogar$;

do $test2$ declare a record; begin select * into a from antes;
  assert not exists(select 1 from auth.users where email like 'teste.%@example.com'), 'logins removidos';
  assert not exists(select 1 from genesis_private.contas_teste_credenciais), 'credenciais removidas';
  assert (select count(*) from genesis_private.usuarios u where genesis_private.registro_ficticio('genesis_private.usuarios',u.usuario_id)
    and u.auth_user_id is null and not u.ativo and u.pessoa_id is not null)=5, 'usuários desativados, sem login';
  assert exists(select 1 from genesis_private.eventos_auditoria e where genesis_private.registro_ficticio('genesis_private.usuarios',e.ator_usuario_id)), 'auditoria preservada';
  assert (select count(*) from genesis_private.eventos_auditoria)>a.aud, 'nenhum evento apagado';
  assert not exists(select 1 from genesis_private.registros_ficticios where tabela in ('auth.users','genesis_private.contas_teste_credenciais')), 'marcas de login removidas';
  assert (select count(*) from public.pessoas p where not genesis_private.registro_ficticio('public.pessoas',p.pessoa_id))=a.reais, 'reais intactos';
end $test2$;
rollback;
select 'contas_teste OK' resultado;
