CREATE OR REPLACE FUNCTION public.cadastrar_funcao_ministerial(op uuid, componente uuid, nome text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare registro uuid; cmd jsonb:=jsonb_build_array(componente,btrim(nome));
begin
 if not genesis_private.permite('gestao',null) then raise exception 'Catálogo restrito à United' using errcode='42501'; end if;
 registro:=genesis_private.iniciar('cadastrar_funcao_ministerial',op,cmd);
 if registro is not null then return registro; end if;
 insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(componente,btrim(nome)) returning funcao_id into registro;
 perform genesis_private.auditar('cadastrar_funcao_ministerial',op,cmd,'funcao_ministerial',registro,null,null);
 return registro;
end;
$function$;

CREATE OR REPLACE FUNCTION public.conceder_acesso(op uuid, usuario_alvo uuid, campus_alvo uuid, novo_papel text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dados jsonb := jsonb_build_array(usuario_alvo,campus_alvo,novo_papel);
begin
  id := genesis_private.iniciar('conceder',op,dados);
  -- Papéis globais usam processo administrativo nominal fora desta RPC.
  if campus_alvo is null or usuario_alvo=genesis_private.ator()
     or not genesis_private.permite('acessos',campus_alvo) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if novo_papel in ('admin_campus','auditor') then
    perform genesis_private.exigir_totp_recente();
  end if;
  if id is not null then return id; end if;
  insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
    values(usuario_alvo,campus_alvo,'campus',novo_papel,genesis_private.ator()) returning atribuicao_id into id;
  perform genesis_private.auditar('conceder',op,dados,'atribuicao',id,campus_alvo,null);
  return id;
end $function$;

CREATE OR REPLACE FUNCTION public.consultar_auditoria(campus_alvo uuid DEFAULT NULL::uuid)
 RETURNS TABLE(evento_id uuid, acao text, ocorrido_em timestamp with time zone, resultado text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not genesis_private.permite('auditar',campus_alvo) then
    raise exception 'Operação indisponível' using errcode='42501';
  end if;
  return query select e.evento_id,e.acao,e.ocorrido_em,e.resultado from genesis_private.eventos_auditoria e
  where genesis_private.permite('auditar',campus_alvo)
    and (campus_alvo is null or e.campus_id=campus_alvo or e.campus_destino_id=campus_alvo)
  order by e.ocorrido_em desc,e.evento_id limit 100;
end
$function$;

CREATE OR REPLACE FUNCTION public.gc_estrutura_salvar(op uuid, campus_alvo uuid, acao text, dados jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dono uuid:=(dados->>'pessoa')::uuid; pastor_id uuid:=(dados->>'pastor')::uuid;
 grupo uuid:=(dados->>'grupo')::uuid; pai uuid:=(dados->>'pai')::uuid; cmd jsonb:=jsonb_build_array(campus_alvo,acao,dados);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Organização de GCs indisponível' using errcode='42501';
 end if;
 id:=genesis_private.iniciar('gc_estrutura_salvar',op,cmd);
 if id is not null then return id; end if;
 if acao in ('supervisao','coordenacao','lider') and
   (not genesis_private.gc_genesiano(dono,campus_alvo) or not exists(select 1 from genesis_private.cadastro_pessoal p
     where p.pessoa_id=dono and p.nascimento<=current_date-interval '18 years')) then
   raise exception 'A pessoa precisa ter 18 anos e vínculo ativo neste campus' using errcode='22023';
 end if;
 if acao in ('grupo','lider','retirar_lider') and
    not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo) then
   raise exception 'GC indisponível neste campus' using errcode='22023';
 end if;
 case acao
 when 'supervisao' then
  if not genesis_private.gc_genesiano(pastor_id,campus_alvo) then raise exception 'Pastor sem vínculo no campus' using errcode='22023'; end if;
  insert into genesis_private.gc_supervisoes(campus_id,nome,pastor,supervisor)
  values(campus_alvo,btrim(dados->>'nome'),pastor_id,dono) returning gc_supervisoes.id into id;
 when 'coordenacao' then
  insert into genesis_private.gc_coordenacoes(campus_id,supervisao,nome,coordenador)
  select campus_alvo,s.id,btrim(dados->>'nome'),dono from genesis_private.gc_supervisoes s where s.id=pai and s.campus_id=campus_alvo and s.fim is null
  returning gc_coordenacoes.id into id;
 when 'grupo' then
  if not exists(select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes s on s.id=c.supervisao
    where c.id=pai and c.campus_id=campus_alvo and c.fim is null and s.fim is null) then
   raise exception 'Coordenação indisponível' using errcode='22023';
  end if;
  update genesis_private.gc_estrutura_grupos e set fim=statement_timestamp() where e.gc_id=grupo and e.fim is null;
  insert into genesis_private.gc_estrutura_grupos(gc_id,coordenacao) values(grupo,pai) returning gc_estrutura_grupos.id into id;
 when 'lider' then
  insert into genesis_private.gc_liderancas(gc_id,pessoa_id) values(grupo,dono) returning gc_liderancas.id into id;
 when 'retirar_lider' then
  update genesis_private.gc_liderancas l set fim=statement_timestamp()
   where l.gc_id=grupo and l.pessoa_id=dono and l.fim is null returning l.id into id;
 when 'encerrar_coordenacao' then
  if exists(select 1 from genesis_private.gc_estrutura_grupos e where e.coordenacao=pai and e.fim is null) then
    raise exception 'Transfira os GCs antes de encerrar a coordenação' using errcode='22023';
  end if;
  update genesis_private.gc_coordenacoes c set fim=statement_timestamp() where c.id=pai and c.campus_id=campus_alvo and c.fim is null returning c.id into id;
 when 'encerrar_supervisao' then
  if exists(select 1 from genesis_private.gc_coordenacoes c where c.supervisao=pai and c.fim is null) then
    raise exception 'Encerre as coordenações antes de encerrar a supervisão' using errcode='22023';
  end if;
  update genesis_private.gc_supervisoes s set fim=statement_timestamp() where s.id=pai and s.campus_id=campus_alvo and s.fim is null returning s.id into id;
 else raise exception 'Ação inválida' using errcode='22023';
 end case;
 if id is null then raise exception 'Atribuição indisponível' using errcode='22023'; end if;
 perform genesis_private.auditar('gc_estrutura_salvar',op,cmd,'estrutura_gc',id,campus_alvo,null);
 return id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.registrar_situacao(op uuid, alvo uuid, situacao text, versao_esperada integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; seq integer; dados jsonb := jsonb_build_array(alvo,situacao,versao_esperada);
begin
  id := genesis_private.iniciar('situacao',op,dados);
  if not genesis_private.permite('gestao',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if id is not null then return id; end if;
  if situacao = 'frequentador' then
    raise exception 'A situação Frequentador está restrita ao histórico legado' using errcode = '22023';
  end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  select coalesce(max(sequencia),0)+1 into seq from genesis_private.historico_situacao_eclesiastica where pessoa_id=alvo;
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,sequencia)
    values(alvo,situacao,genesis_private.ator(),seq) returning historico_id into id;
  perform genesis_private.auditar('situacao',op,dados,'historico_situacao',id,null,null);
  return id;
end $function$;

CREATE OR REPLACE FUNCTION public.revisar_autocadastro(op uuid, solicitacao uuid, campus_alvo uuid, aprovar boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a genesis_private.autocadastros%rowtype; pid uuid; resposta uuid;
  cmd jsonb:=jsonb_build_array(solicitacao,campus_alvo,aprovar);
begin
  if not genesis_private.pessoas_admin(campus_alvo) or aprovar is null then raise exception 'Operação indisponível' using errcode='42501';end if;
  resposta:=genesis_private.iniciar('revisar_autocadastro',op,cmd);
  if resposta is not null then return resposta;end if;
  select * into a from genesis_private.autocadastros where solicitacao_id=solicitacao and campus_id=campus_alvo for update;
  if not found or a.estado<>'pendente' then raise exception 'Solicitação indisponível' using errcode='22023';end if;
  if aprovar then
    if a.autor_auth_id is null then raise exception 'Conta do solicitante indisponível' using errcode='22023';end if;
    if a.responsavel_id is null and exists(select 1 from genesis_private.usuarios where auth_user_id=a.autor_auth_id) then
      raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';
    end if;
    pid:=genesis_private.criar_pessoa_ficha(campus_alvo,a.dados,a.responsavel_id);
    if a.responsavel_id is null then
      insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a.autor_auth_id,pid,true);
    end if;
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,
        forma,aceito_em,registrado_em,registrado_por_usuario_id)
      select pid,t,coalesce(a.responsavel_id,pid),case when a.responsavel_id is null then 'propria_pessoa' else 'responsavel_legal' end,
        'digital',a.enviado_em,clock_timestamp(),genesis_private.ator() from unnest(array[a.termo_sistema,a.termo_genesiano]) t where t is not null;
  end if;
  update genesis_private.autocadastros set estado=case when aprovar then 'aprovado' else 'recusado' end,
    dados=null,pessoa_id=pid,revisado_em=statement_timestamp() where solicitacao_id=solicitacao;
  perform genesis_private.auditar('revisar_autocadastro',op,cmd,'autocadastro',solicitacao,campus_alvo,null);
  return solicitacao;
end $function$;

CREATE OR REPLACE FUNCTION public.revogar_acesso(op uuid, alvo uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; campus_alvo uuid; papel_alvo text; dados jsonb := jsonb_build_array(alvo);
begin
  id := genesis_private.iniciar('revogar',op,dados);
  if not genesis_private.permite('acessos',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  select a.papel into papel_alvo from genesis_private.atribuicoes_acesso a
   where a.atribuicao_id=alvo for update;
  if papel_alvo in ('admin_campus','auditor','united_gestao','united_acessos') then
    perform genesis_private.exigir_totp_recente();
  end if;
  if id is not null then return id; end if;
  update genesis_private.atribuicoes_acesso set revogado_em=clock_timestamp(),revogado_por_usuario_id=genesis_private.ator()
    where atribuicao_id=alvo and revogado_em is null returning campus_id into campus_alvo;
  if not found then raise exception 'Atribuição indisponível' using errcode='22023'; end if;
  perform genesis_private.auditar('revogar',op,dados,'atribuicao',alvo,campus_alvo,null);
  return alvo;
end $function$;

CREATE OR REPLACE FUNCTION public.transferir_vinculo(op uuid, alvo uuid, origem uuid, destino uuid, versao_esperada integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; anterior uuid; instante timestamptz; dados jsonb := jsonb_build_array(alvo,origem,destino,versao_esperada);
begin
  id := genesis_private.iniciar('transferir',op,dados);
  if origem is null or destino is null or origem=destino or not genesis_private.permite('gestao',origem)
     or not genesis_private.permite('gestao',destino) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if id is not null then return id; end if;
  if exists(select 1 from genesis_private.vinculos_pessoa_campus where pessoa_id=alvo and campus_id=destino and fim_em is null) then
    raise exception 'Destino já possui vínculo vigente' using errcode='23505';
  end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  instante := clock_timestamp();
  update genesis_private.vinculos_pessoa_campus set fim_em=instante,
    encerrado_por_usuario_id=genesis_private.ator(),motivo_encerramento='transferencia'
    where pessoa_id=alvo and campus_id=origem and fim_em is null and inicio_em<instante
    returning vinculo_id into anterior;
  if not found then raise exception 'Origem sem vínculo vigente' using errcode='22023'; end if;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em,origem_vinculo_id,autorizacao_simultanea)
    select alvo,destino,instante,anterior,autorizacao_simultanea
    from genesis_private.vinculos_pessoa_campus where vinculo_id=anterior returning vinculo_id into id;
  perform genesis_private.auditar('transferir',op,dados,'vinculo',id,origem,destino);
  return id;
end $function$;
create function genesis_private.escala_limites_ciclo(data_local date) returns jsonb
language sql immutable strict set search_path='' as $$
 with mes as (
  select (date_trunc('month',data_local::timestamp)+interval '1 month')::date proximo
 ), ciclo as (
  select proximo,proximo-11 as abertura,proximo-7 as ajustes,proximo-4 as publicacao from mes
 )
 select jsonb_build_object('mes_servico',proximo,'abertura',abertura,'ajustes',ajustes,
   'publicar_ate',publicacao,'fase',case
     when data_local<abertura then 'aguardando'
     when data_local<ajustes then 'autoescala'
     when data_local<publicacao then 'ajustes'
     when data_local=publicacao then 'publicacao'
     else 'prazo_encerrado' end)
 from ciclo
$$;

create function public.escala_ciclo_mensal(campus_alvo uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare fuso text;
begin
 if campus_alvo is null or not genesis_private.pode_consultar_mapa(campus_alvo) then
   raise exception 'Ciclo mensal indisponível' using errcode='42501';
 end if;
 select c.fuso_iana into strict fuso from public.campus c where c.campus_id=campus_alvo and c.ativo;
 return genesis_private.escala_limites_ciclo((statement_timestamp() at time zone fuso)::date)
   ||jsonb_build_object('fuso',fuso);
end;
$$;
revoke all on function genesis_private.escala_limites_ciclo(date),public.escala_ciclo_mensal(uuid)
 from public,anon,authenticated,service_role;
grant execute on function public.escala_ciclo_mensal(uuid) to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('mfa-operacoes','Segurança e 2FA','Operações ordinárias dispensam desafio TOTP. Permissões administrativas críticas continuam protegidas.',
 'Matriz de segurança e 2FA','0.5.0-rc.11','0.5.0-rc.12','A designar',date '2026-12-02'),
 ('ciclo-mensal','Elaboração de Escalas','Painel da Agenda apresenta calendário calculado pelo fuso local para o ciclo mensal.',
 'Ciclo mensal de Escalas','0.5.0-rc.11','0.5.0-rc.12','A designar',date '2026-12-02');
