begin;
set local plpgsql.check_asserts=on;
do $test$
<<gc_adendo13>>
declare
 b uuid; r uuid; ga uuid; gb uuid; gc_rio uuid; sup uuid; coord uuid; lider uuid; outro uuid;
 pa uuid; pc uuid; pl uuid; pv uuid; autor uuid; assinatura text; claims text[] := '{}';
 data_gc date:=current_date-8; encontro uuid; vinculo uuid; plano uuid; i int; pessoa uuid; conta uuid; sessao uuid; u uuid;
begin
 assert not has_function_privilege('anon','public.gc_localizar_visitante(uuid,uuid,text)','execute');
 assert not has_table_privilege('authenticated','genesis_private.gc_frequencias','select'), 'Frequência bruta exposta';
 select campus_id into strict b from public.campus where codigo='bahia';
 select campus_id into strict r from public.campus where codigo='rio';
 for i in 1..4 loop
   conta:=gen_random_uuid();sessao:=gen_random_uuid();
   insert into auth.users(id,email,email_confirmed_at) values(conta,'gc-ficticio-'||conta||'@example.invalid',now());
   insert into auth.sessions(id,user_id) values(sessao,conta);
   insert into public.pessoas(nome) values('Genesiano fictício GC '||i) returning pessoa_id into pessoa;
   insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into u;
   insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,b,now()-interval '90 days');
   insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
     values(pessoa,'genesiano',u,b,1);
   claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
   case i when 1 then pa:=pessoa; autor:=u; when 2 then pc:=pessoa; when 3 then pl:=pessoa; when 4 then pv:=pessoa; end case;
 end loop;
 insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
 values(autor,'global','united_gestao',autor);
 insert into genesis_private.gcs(campus_id,nome,bairro,endereco,endereco_autorizado,dia_semana,horario,criado_em)
 values(b,'GC fictício origem','Zona fictícia','Rua fictícia 1',true,extract(dow from data_gc),'19:00',now()-interval '90 days') returning gc_id into ga;
 insert into genesis_private.gcs(campus_id,nome,bairro,endereco,dia_semana,horario,criado_em)
 values(b,'GC fictício destino','Zona fictícia','Rua fictícia 2',extract(dow from data_gc),'19:00',now()-interval '90 days') returning gc_id into gb;
 insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario,criado_em)
 values(r,'GC fictício de outro campus','Zona fictícia',extract(dow from data_gc),'19:00',now()-interval '90 days') returning gc_id into gc_rio;
 insert into genesis_private.gc_supervisoes(campus_id,nome,pastor,supervisor) values(b,'Supervisão fictícia',pa,pa) returning id into sup;
 insert into genesis_private.gc_coordenacoes(campus_id,supervisao,nome,coordenador) values(b,sup,'Coordenação fictícia',pc) returning id into coord;
 insert into genesis_private.gc_estrutura_grupos(gc_id,coordenacao) values(ga,coord),(gb,coord);
 insert into genesis_private.gc_liderancas(gc_id,pessoa_id,inicio) values(ga,pl,now()-interval '30 days');
 perform set_config('request.jwt.claims',claims[1],true);
 perform public.alternar_modo_sessao(gen_random_uuid(),false);
 insert into genesis_private.gc_participacoes(gc_id,pessoa_id,principal,concordancia,registrada_por,iniciada_em)
 values(ga,pv,true,'Concordância fictícia',autor,now()-interval '40 days') returning participacao_id into vinculo;
 insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por)
 values(pv,(current_date-interval '11 years')::date,autor);
 assert (select (g->>'capacidade_contagem')::int=0 and (g->>'vinculados')::int=1
   from jsonb_array_elements(public.gc_estrutura(b)->'grupos') g where g->>'id'=ga::text);
 update genesis_private.cadastro_pessoal set nascimento=(current_date-interval '12 years 1 month')::date where pessoa_id=pv;
 assert (select (g->>'capacidade_contagem')::int=1
   from jsonb_array_elements(public.gc_estrutura(b)->'grupos') g where g->>'id'=ga::text);
 assert jsonb_array_length(public.gc_origens_visita(gc_rio))=4;
 assert public.gc_localizar_visitante(gc_rio,b,'Genesiano fictício GC 4')->0->>'id'=pv::text;
 assert public.gc_localizar_visitante(gc_rio,r,'Genesiano fictício GC 4')='[]'::jsonb;
 encontro:=public.gc_resultado_salvar(gen_random_uuid(),gc_rio,data_gc,'realizado','{"tema":"Visita fictícia"}');
 assert public.gc_registrar_visita(gen_random_uuid(),encontro,pv,b)=encontro;
 assert public.gc_registrar_visita(gen_random_uuid(),encontro,pv,b)=encontro;
 assert (select count(*) from genesis_private.gc_avisos_visita av where av.encontro=gc_adendo13.encontro)=3;
 assert jsonb_array_length(public.gc_avisos_visitas())=1;
 perform set_config('request.jwt.claims',claims[4],true);
 assert public.gc_avisos_visitas()='[]'::jsonb;
 assert jsonb_array_length(public.gc_avisos_visitas(true))=1;
 assert public.gc_localizar_visitante(gc_rio,b,'Genesiano fictício GC 4')='[]'::jsonb;
 perform set_config('request.jwt.claims',claims[1],true);
 begin
   perform public.gc_vincular(gen_random_uuid(),b,gb,pv,true,'Consentimento fictício duplicado');
   raise exception 'Vínculo formal duplicado';
 exception when unique_violation then null; end;
 assert public.agenda_consultar(b,data_gc-1,data_gc+1)::text not like '%GC fictício%', 'GC vazou na Agenda';
 perform set_config('request.jwt.claims',claims[4],true);
 assert not (public.contexto_modo_sessao()->>'alternavel')::boolean;
 assert (public.contexto_modo_sessao()->>'genesiano')::boolean;
 assert public.gc_diretorio(b)::text like '%Rua fictícia 1%' and public.gc_diretorio(b)::text not like '%Rua fictícia 2%';
 assert public.gc_diretorio(r)='[]'::jsonb and public.gc_participantes_escopo(ga)='[]'::jsonb;
 assert public.gc_mapa_estrutura(b)::text not like '%Genesiano fictício GC 4%';
 perform set_config('request.jwt.claims',claims[2],true);
 perform public.alternar_modo_sessao(gen_random_uuid(),false);
 assert not has_table_privilege('authenticated','genesis_private.gc_visitas','select');
 assert jsonb_array_length(public.gc_avisos_visitas())=1;
 assert public.gc_cobrar_encontro(gen_random_uuid(),ga,data_gc,'Cobrança fictícia') is not null;
 assert jsonb_array_length(public.gc_historico_cobrancas(ga,data_gc,data_gc))=1;
 begin
   perform public.gc_cobrar_encontro(gen_random_uuid(),gc_rio,data_gc,null);
   raise exception 'Cobrança fora do campus permitida';
 exception when insufficient_privilege then null; end;
 perform set_config('request.jwt.claims',claims[3],true);
 perform public.alternar_modo_sessao(gen_random_uuid(),false);
 assert jsonb_array_length(public.gc_avisos_visitas())=1;
 assert genesis_private.gc_competencia(ga)=1 and genesis_private.gc_competencia(gb)=0 and genesis_private.gc_competencia(gc_rio)=0;
 assert public.gc_encontros(ga,data_gc,data_gc)->0->>'situacao'='sem_registro';
 assert exists(select 1 from jsonb_array_elements(public.gc_meus_lembretes()) l
   where l->>'dia'=data_gc::text and l->'cobranca'->>'mensagem'='Cobrança fictícia');
 begin
   perform public.gc_cobrar_encontro(gen_random_uuid(),ga,data_gc,null);
   raise exception 'Líder obteve competência de cobrança';
 exception when insufficient_privilege then null; end;
 begin
   perform public.gc_resultado_salvar(gen_random_uuid(),ga,data_gc,'nao_realizado','{}');
   raise exception 'Encontro não realizado aceito sem justificativa';
 exception when check_violation then null; end;
 encontro:=public.gc_resultado_salvar(gen_random_uuid(),ga,data_gc,'nao_realizado','{"motivo":"Motivo fictício"}');
 assert not exists(select 1 from jsonb_array_elements(public.gc_meus_lembretes()) l where l->>'dia'=data_gc::text);
 begin
   perform public.gc_frequencia_salvar(gen_random_uuid(),encontro,pv,'ausente');
   raise exception 'Frequência em encontro não realizado';
 exception when insufficient_privilege then null; end;
 assert jsonb_array_length(public.gc_participantes_escopo(ga))=1;
 assert not genesis_private.gc_lancamento_pendente(ga,encontro,data_gc,statement_timestamp()-interval '23 hours 59 minutes','sem_registro');
 assert genesis_private.gc_lancamento_pendente(ga,encontro,data_gc,statement_timestamp()-interval '24 hours','sem_registro');
 assert not genesis_private.gc_lancamento_pendente(ga,encontro,data_gc,statement_timestamp()-interval '25 hours','nao_realizado');
 encontro:=public.gc_resultado_salvar(gen_random_uuid(),ga,data_gc-7,'realizado','{"tema":"Frequência fictícia"}');
 assert public.gc_frequencia(encontro)->0->>'situacao'='pendente';
 assert (public.gc_encontros(ga,data_gc-7,data_gc-7)->0->>'pendente')::boolean;
 perform public.gc_frequencia_salvar(gen_random_uuid(),encontro,pv,'presente');
 assert not (public.gc_encontros(ga,data_gc-7,data_gc-7)->0->>'pendente')::boolean;
 assert public.gc_encontros(ga,data_gc-7,data_gc-7)->0->'frequencia'
  = '{"principal":1,"adolescentes":1,"criancas":0,"sem_idade":0,"total":1}'::jsonb;
 for i in 2..4 loop
   encontro:=public.gc_resultado_salvar(gen_random_uuid(),ga,data_gc-7*i,'realizado','{"tema":"Ausência fictícia"}');
   perform public.gc_frequencia_salvar(gen_random_uuid(),encontro,pv,'ausente');
 end loop;
 assert public.gc_alertas_ausencias()='[]'::jsonb;
 encontro:=md5('gcs:'||ga||':'||(data_gc-7))::uuid;
 perform public.gc_frequencia_salvar(gen_random_uuid(),encontro,pv,'ausente');
 assert public.gc_alertas_ausencias()->0->>'ausencias'='3';
 perform public.gc_frequencia_salvar(gen_random_uuid(),encontro,pv,'presente');
 assert public.gc_alertas_ausencias()='[]'::jsonb;
 perform set_config('request.jwt.claims',claims[2],true);
 assert genesis_private.gc_competencia(ga)=2 and genesis_private.gc_competencia(gb)=2 and genesis_private.gc_competencia(gc_rio)=0;
 encontro:=public.gc_resultado_salvar(gen_random_uuid(),gb,data_gc,'realizado','{"tema":"Tema fictício","visitantes":1}');
 perform public.gc_frequencia_salvar(gen_random_uuid(),encontro,pv,'visitante');
 assert public.gc_frequencia(encontro)->0->>'situacao'='visitante';
 assert public.gc_participantes_escopo(gb)='[]'::jsonb;
 plano:=public.gc_multiplicacao_planejar(gen_random_uuid(),ga,jsonb_build_array(jsonb_build_object('participacao',vinculo,'destino',gb)));
 assert jsonb_array_length(public.gc_multiplicacao_detalhar(plano))=1;
 perform public.gc_multiplicacao_efetivar(gen_random_uuid(),plano);
 assert jsonb_array_length(public.gc_participantes_escopo(gb))=1;
 assert public.gc_participantes_escopo(ga)='[]'::jsonb;
 assert (select count(*) from genesis_private.gc_participacoes v where v.pessoa_id=pv)=2;
 perform set_config('request.jwt.claims',claims[4],true);
 assert public.gc_meus_avisos()->0->>'destino'='GC fictício destino';
 perform public.gc_marcar_aviso(plano);
 assert public.gc_meus_avisos()='[]'::jsonb;
 perform set_config('request.jwt.claims',claims[1],true);
 perform public.alternar_modo_sessao(gen_random_uuid(),true);
 assert (public.contexto_sessao_aplicacao()->'modo'->>'genesiano')::boolean;
 assert public.contexto_sessao_aplicacao()->'pessoas'->>'gestao'='false';
 assert public.gc_historico_cobrancas(ga,data_gc,data_gc)='[]'::jsonb;
 assert genesis_private.gc_competencia(ga)=0 and public.gc_participantes_escopo(gb)='[]'::jsonb;
end;
$test$;
select 'adendo08_visita_intercampus_historico_avisos_ok' as resultado;
rollback;
