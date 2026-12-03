begin;
set local plpgsql.check_asserts=on;
do $test$
declare a uuid:=gen_random_uuid(); s1 uuid:=gen_random_uuid(); s2 uuid:=gen_random_uuid();
 u uuid; pessoa uuid; b uuid; r uuid; gc uuid; vg uuid; funcao uuid; tipo uuid; atv uuid; occ uuid;
 dia date:=current_date+30; dados jsonb; jwt1 text; jwt2 text; componente uuid;
begin
 assert not has_function_privilege('anon','public.alternar_modo_sessao(uuid,boolean)','execute');
 assert not has_table_privilege('authenticated','genesis_private.sessoes_modo_genesiano','select');
 assert not has_table_privilege('authenticated','genesis_private.escala_necessidades','insert');
 select campus_id into strict b from public.campus where codigo='bahia';
 select campus_id into strict r from public.campus where codigo='rio';
 select componente_id into strict componente from public.componentes_institucionais where codigo='gc';
 select tipo_id into strict tipo from genesis_private.agenda_tipos where campus_id=b and referencia='reuniao';
 insert into auth.users(id,email,email_confirmed_at) values(a,'modo-teste-'||a||'@example.invalid',now());
 insert into auth.sessions(id,user_id) values(s1,a),(s2,a);
 insert into public.pessoas(nome) values('Pessoa fictícia do modo de sessão') returning pessoa_id into pessoa;
 insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(a,true,pessoa) returning usuario_id into u;
 insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
 values(u,'global','united_gestao',u);
 insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,b,now());
 insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
 values(pessoa,'genesiano',u,b,1);
 jwt1:=jsonb_build_object('sub',a,'role','authenticated','aal','aal1','session_id',s1)::text;
 jwt2:=jsonb_build_object('sub',a,'role','authenticated','aal','aal1','session_id',s2)::text;
 perform set_config('request.jwt.claims',jwt1,true);
 assert (public.contexto_modo_sessao()->>'alternavel')::boolean;
 assert (public.contexto_modo_sessao()->>'genesiano')::boolean;
 assert not genesis_private.permite('gestao',b);
 perform public.alternar_modo_sessao(gen_random_uuid(),false);
 assert genesis_private.permite('gestao',b);
 insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario,criado_em)
 values(b,'GC fictício da sessão','Bairro de teste',3,'19:00',now()-interval '30 days') returning gc_id into gc;
 vg:=public.gc_vincular(gen_random_uuid(),b,gc,pessoa,true,'Consentimento fictício registrado');
 assert jsonb_array_length(public.meus_gcs())=1;
 assert jsonb_array_length(public.gc_participantes(b,gc))=1;
 assert public.gc_registrar_encontro(gen_random_uuid(),b,gc,current_date-(extract(dow from current_date)::int+4)%7-7,
    'Tema fictício',2) is not null;
 assert (public.gc_acompanhamento(b,gc)->>'visitantes')::int=2;
 begin
   perform public.cadastrar_funcao_ministerial(gen_random_uuid(),componente,'Função fictícia sem 2FA');
   raise exception 'Sem 2FA foi aceito';
 exception when insufficient_privilege then null; end;
 insert into genesis_private.funcoes_ministeriais(componente_id,nome)
 values(componente,'Função fictícia do ensaio') returning funcao_id into funcao;
 dados:=jsonb_build_object('tipo_id',tipo,'titulo','Escala fictícia de preparação','modalidade','presencial',
   'inicio',dia||'T09:00','fim',dia||'T10:00','estado','confirmada','visibilidade','campus','frequencia','unica');
 atv:=public.agenda_criar_atividade(gen_random_uuid(),b,dados);
 occ:=md5('agenda:'||atv||':'||dia)::uuid;
 assert public.escala_salvar_necessidade(gen_random_uuid(),b,occ,dia,funcao,0,3,'Teste')=occ;
 assert (public.escala_planejamento(b,occ,dia)->'necessidades'->0->>'vagas')::int=3;
 assert (public.alternar_modo_sessao(gen_random_uuid(),true)->>'genesiano')::boolean;
 perform set_config('request.jwt.claims',jwt1,true);
 assert not genesis_private.permite('catalogo',b);
 assert genesis_private.ator()=u;
 assert jsonb_array_length(public.campus_mapa_institucional())=1;
 assert public.salvar_disponibilidade(gen_random_uuid(),b,null,'{"tipo":"habitual","dia":2,"hora_inicio":"18:00","hora_fim":"21:00"}') is not null;
 assert jsonb_array_length(public.minha_disponibilidade(b))=1;
 assert public.minha_disponibilidade(r)='[]'::jsonb;
 assert jsonb_array_length(public.meus_gcs())=1;
 begin
   perform public.agenda_consultar(r,dia,dia);
   raise exception 'Outro campus acessível';
 exception when insufficient_privilege then null; end;
 begin
   perform public.gc_participantes(b,gc);
   raise exception 'Participantes acessíveis em modo restrito';
 exception when insufficient_privilege then null; end;
 begin
   perform public.escala_planejamento(b,occ,dia);
   raise exception 'Escalas acessíveis em modo restrito';
 exception when insufficient_privilege then null; end;
 perform set_config('request.jwt.claims',jwt2,true);
 assert (public.contexto_modo_sessao()->>'genesiano')::boolean;
 assert not genesis_private.permite('gestao',r);
 perform public.alternar_modo_sessao(gen_random_uuid(),false);
 assert genesis_private.permite('gestao',r);
 perform set_config('request.jwt.claims',jwt1,true);
 assert not (public.alternar_modo_sessao(gen_random_uuid(),false)->>'genesiano')::boolean;
 assert genesis_private.permite('gestao',r);
 perform public.gc_encerrar_participacao(gen_random_uuid(),b,vg,'Encerramento fictício');
 assert jsonb_array_length(public.meus_gcs())=0;
 perform set_config('request.jwt.claims',jwt2,true);
 delete from auth.sessions where id=s2;
 assert not genesis_private.permite('catalogo',b);
end;
$test$;
select 'modo_genesiano_padrao_e_sessoes_independentes' as resultado;
rollback;
