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
