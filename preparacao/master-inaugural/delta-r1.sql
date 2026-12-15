-- Delta inaugural Master United · revisão r1 sobre 40a02e2 (Engenheiro 02), conduzida pelo Engenheiro 01.
-- Base exigida: instalação inativa 2745131 (blob a5e286c), sem recibo e com revisão zero. Não reinstala 2745131.
-- Diferenças em relação a 40a02e2 (parecer a7cd449):
--  (1) pa_v02.delta_inaugural_origem guarda a definição e a ACL originais das três funções nativas tocadas,
--      para a reversão transacional reverter-delta.sql restaurar exatamente o estado anterior.
--  (2) genesis_private.sessao_elegivel_para_modo passa a aceitar o titular Master United vigente (guarda de contrato RC78).
--      Sem isso, um titular sem papel legado nunca entra no Modo Gestão e meu_titular_united()/lideranca_nomeador()
--      ficam falsos (dependência circular). Nada muda enquanto não houver titular vigente.
-- O restante é idêntico a 40a02e2. Nenhuma designação, prova, escopo, perfil, conta ou credencial pré-cadastrados.
BEGIN;
-- A fase de instalação só prossegue no estado inicial, sem concessão anterior.
DO $check$ BEGIN
  IF NOT EXISTS(SELECT FROM pa_v02.state WHERE id AND NOT enabled AND revision=0)
     OR EXISTS(SELECT FROM pa_v02.recibo_inaugural_homologa) THEN
    RAISE EXCEPTION 'Estado incompatível com instalação do delta inaugural';
  END IF;
END $check$;
-- (1) Retrato das funções nativas antes do delta (definição integral e ACL), usado só pela reversão.
CREATE TABLE pa_v02.delta_inaugural_origem (
 objeto regprocedure PRIMARY KEY, definicao text NOT NULL, fonte_md5 text NOT NULL, acl text,
 registrado_em timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE pa_v02.delta_inaugural_origem ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pa_v02.delta_inaugural_origem FROM PUBLIC, anon, authenticated, service_role;
INSERT INTO pa_v02.delta_inaugural_origem(objeto,definicao,fonte_md5,acl)
SELECT p.oid::regprocedure, pg_get_functiondef(p.oid), md5(p.prosrc), p.proacl::text FROM pg_proc p
WHERE p.oid IN ('pa_v02.aplicar_ato_inaugural()'::regprocedure,'genesis_private.lideranca_nomeador(uuid)'::regprocedure,
                'genesis_private.sessao_elegivel_para_modo()'::regprocedure);
DO $snap$ BEGIN
  -- Integridade da base 2745131: corpo de aplicar_ato_inaugural idêntico ao blob a5e286c, admitindo só diferença de
  -- finais de linha (CRLF/LF) e de espaços no fim das linhas, que o SQL Editor ou a cópia podem alterar. md5 original ddb1a44c….
  IF (SELECT md5(btrim(regexp_replace(replace(prosrc,E'\r\n',E'\n'),E'[ \t\r]+(\n|$)',E'\\1','g'),E' \t\r\n')) FROM pg_proc WHERE oid='pa_v02.aplicar_ato_inaugural()'::regprocedure)<>'663aa32ab2e32434f65312b97df4e417'
     OR (SELECT md5(prosrc) FROM pg_proc WHERE oid='genesis_private.lideranca_nomeador(uuid)'::regprocedure)<>'654dbda64344c015e0a95b62ac5dcb21' THEN
    RAISE EXCEPTION 'Base 2745131 ou contrato RC78 divergente';
  END IF;
  IF (SELECT count(*) FROM pa_v02.delta_inaugural_origem)<>3 THEN RAISE EXCEPTION 'Retrato das funções nativas incompleto'; END IF;
END $snap$;
CREATE TABLE pa_v02.designacao_inaugural (
 ato text PRIMARY KEY CHECK(ato='954415a'),
 projeto text NOT NULL CHECK(projeto='parpcubvauslnoxszdis'),
 operadora uuid NOT NULL, titular uuid NOT NULL CHECK(titular<>operadora),
 sessao uuid NOT NULL, inicio timestamptz NOT NULL, vence timestamptz NOT NULL CHECK(vence>inicio),
 evidencia bytea NOT NULL CHECK(octet_length(evidencia)=32),
 revogado boolean NOT NULL DEFAULT false, impedido boolean NOT NULL DEFAULT true
);
ALTER TABLE pa_v02.designacao_inaugural ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pa_v02.designacao_inaugural FROM PUBLIC, anon, authenticated, service_role;

-- O canal de custódia fornece o SHA-256 independente do documento normalizado.
-- Esta função não é acessível ao aplicativo. Nenhum emissor é provisionado.
CREATE FUNCTION pa_v02.receber_designacao_inaugural(
    documento jsonb, digest_validado bytea
) RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE d pa_v02.designacao_inaugural; conteudo bytea;
BEGIN
  SELECT * INTO STRICT d FROM jsonb_populate_record(NULL::pa_v02.designacao_inaugural,documento);
  conteudo:=sha256(convert_to(jsonb_build_array(d.ato,d.projeto,d.operadora,d.titular,d.sessao,
    extract(epoch from d.inicio),extract(epoch from d.vence),encode(d.evidencia,'hex'))::text,'UTF8'));
  IF NOT EXISTS(SELECT FROM pa_v02.custodia_inaugural c WHERE c.ato=d.ato AND c.digest=conteudo FOR SHARE)
     OR digest_validado IS NULL OR conteudo IS DISTINCT FROM digest_validado OR
     d.revogado IS DISTINCT FROM false OR d.impedido IS DISTINCT FROM false OR
     d.vence<=clock_timestamp() OR d.inicio>clock_timestamp() THEN RAISE insufficient_privilege; END IF;
  INSERT INTO pa_v02.designacao_inaugural SELECT d.*;

END $$;
REVOKE ALL ON FUNCTION pa_v02.receber_designacao_inaugural(jsonb,bytea) FROM PUBLIC,anon,authenticated,service_role;

-- A sessão inaugural não depende de acesso prévio ao Modo Gestão.
CREATE FUNCTION pa_v02.sessao_inaugural() RETURNS TABLE(actor uuid,session_id uuid)
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT u.usuario_id,s.id FROM auth.sessions s JOIN genesis_private.usuarios u
 ON u.auth_user_id=s.user_id AND u.ativo AND u.usuario_id=genesis_private.ator()
 WHERE s.user_id=auth.uid() AND s.id::text=auth.jwt()->>'session_id'
 AND (s.not_after IS NULL OR s.not_after>statement_timestamp()) AND auth.jwt()->>'aal'='aal2'
$$;
REVOKE ALL ON FUNCTION pa_v02.sessao_inaugural() FROM PUBLIC,anon,authenticated,service_role;
create or replace function pa_v02.aplicar_ato_inaugural() returns uuid language plpgsql security definer set search_path='' as $$
declare perfil_master text; escopo_united text; sess record; m pa_v02.mandato_inaugural; rid uuid:=gen_random_uuid(); alvo uuid; revisao bigint;
begin
 select * into sess from pa_v02.sessao_inaugural();
 if not found then raise insufficient_privilege; end if;
 perform genesis_private.exigir_totp_recente();
 -- Fonte e digest são privados, mantidos por custódia institucional segregada.
 perform 1 from pa_v02.designacao_inaugural d
 join pa_v02.custodia_inaugural c on c.ato=d.ato and c.digest=sha256(convert_to(
 jsonb_build_array(d.ato,d.projeto,d.operadora,d.titular,d.sessao,extract(epoch from d.inicio),extract(epoch from d.vence),encode(d.evidencia,'hex'))::text,'UTF8'))
 where d.ato='954415a' and d.operadora=auth.uid() and d.sessao=sess.session_id and not d.revogado and not d.impedido
 and d.inicio<=clock_timestamp() and d.vence>clock_timestamp() for update of d for share of c;
 if not found then raise insufficient_privilege; end if;
 insert into pa_v02.mandato_inaugural(ato,operadora,titular,vence,inicio,sessao,projeto,evidencia,revogado,impedido)
 select ato,operadora,titular,vence,inicio,sessao,projeto,evidencia,revogado,impedido from pa_v02.designacao_inaugural where ato='954415a'
 on conflict(ato) do nothing;
 select * into m from pa_v02.mandato_inaugural where ato='954415a' for update;
 if not found or m.operadora=m.titular or m.operadora is distinct from auth.uid()
 or m.sessao is distinct from sess.session_id or m.projeto<>'parpcubvauslnoxszdis'
 or m.inicio>clock_timestamp() or m.vence<=clock_timestamp() or m.revogado or m.impedido
 or octet_length(m.evidencia)<>32 or not exists (
 select from pa_v02.custodia_inaugural c where c.ato=m.ato and c.digest=sha256(convert_to(
 jsonb_build_array(m.ato,m.projeto,m.operadora,m.titular,m.sessao,extract(epoch from m.inicio),extract(epoch from m.vence),encode(m.evidencia,'hex'))::text,'UTF8')) for share) then raise insufficient_privilege; end if;
 select usuario_id into strict alvo from genesis_private.usuarios where ativo and auth_user_id=m.titular for share;
 if alvo=sess.actor then raise insufficient_privilege; end if;
 select revision into strict revisao from pa_v02.state where id for update;
 select referencia_auditoria into rid from pa_v02.recibo_inaugural_homologa where ato=m.ato and operador_auth=m.operadora and beneficiario_auth=m.titular and sessao_operador=m.sessao;
 if found then return rid; end if;
 if exists(select from pa_v02.recibo_inaugural_homologa where ato=m.ato) then raise insufficient_privilege; end if;
 rid:=gen_random_uuid();
 if exists(select from pa_v02.assignment a join pa_v02.profile p on p.id=a.profile join pa_v02.scope s on s.id=a.scope where p.kind='master' and s.kind='united' and a.revoked is null) then raise insufficient_privilege; end if;
 if revisao<>0 or exists(select from pa_v02.state where enabled) then raise insufficient_privilege; end if;
 insert into pa_v02.scope(id,kind) values('master-united-inaugural','united');
 insert into pa_v02.profile(id,kind,owner_scope) values('master-united-inaugural','master','master-united-inaugural');
 update pa_v02.state set enabled=true where id;
 select p.id,s.id into strict perfil_master,escopo_united from pa_v02.profile p
 join pa_v02.scope s on s.id=p.owner_scope where p.kind='master' and s.kind='united';
 insert into pa_v02.assignment(id,person,profile,scope,source,begins) values(rid,alvo,perfil_master,escopo_united,m.ato,statement_timestamp());
 insert into pa_v02.canonical_origin values(rid,m.ato);
 insert into pa_v02.prova_titular values(rid,alvo,m.titular,m.ato,statement_timestamp(),null,null);
 update pa_v02.state set revision=revision+1 where id;
 insert into pa_v02.journal(actor,op,command,justification,before_state,after_state,revision)
 values(sess.actor,rid,jsonb_build_object('ato',m.ato),'Ato inaugural 954415a','{}',jsonb_build_object('assignment',rid),revisao+1);
 insert into pa_v02.recibo_inaugural_homologa(ato,operador_auth,beneficiario_auth,sessao_operador,referencia_auditoria)
 values(m.ato,m.operadora,m.titular,sess.session_id,rid);
perform genesis_private.auditar('master_inaugural',rid,jsonb_build_object('ato',m.ato),'assignment',rid,null,null);
 return rid;
end $$;

CREATE FUNCTION public.confirmar_ato_954415a() RETURNS uuid
LANGUAGE sql SECURITY DEFINER SET search_path='' AS $$ SELECT pa_v02.aplicar_ato_inaugural() $$;
REVOKE ALL ON FUNCTION public.confirmar_ato_954415a() FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.confirmar_ato_954415a() TO authenticated;
CREATE FUNCTION public.meu_titular_united() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT FROM pa_v02.titular_vigente v
 JOIN auth.sessions s ON s.user_id=v.auth_user_id AND s.id::text=auth.jwt()->>'session_id'
 WHERE v.auth_user_id=auth.uid() AND v.usuario_id=genesis_private.ator()
 AND (s.not_after IS NULL OR s.not_after>statement_timestamp())
 AND EXISTS(SELECT FROM pa_v02.state WHERE enabled)
 AND genesis_private.modo_genesiano_ativo() IS FALSE)
$$;
REVOKE ALL ON FUNCTION public.meu_titular_united() FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.meu_titular_united() TO authenticated;
-- Protege a definição de Gestão versionada contra substituição de uma revisão divergente.
DO $verify$
BEGIN
 IF (SELECT prosrc FROM pg_proc WHERE oid=to_regprocedure('genesis_private.lideranca_nomeador(uuid)'))
 IS DISTINCT FROM $rc78$
  select campus is not null and genesis_private.connect_pessoa() is not null
    and exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) and (
    genesis_private.pessoas_admin(campus)
    or ((genesis_private.base_funcao(campus,'pastor_responsavel')
         or genesis_private.secretaria_nomeadora(genesis_private.connect_pessoa(),campus))
      and not genesis_private.modo_genesiano_ativo()
      and coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false)
      and exists(select 1 from auth.sessions s where s.user_id=auth.uid() and s.id::text=auth.jwt()->>'session_id'
        and (s.not_after is null or s.not_after>statement_timestamp()))))
$rc78$
 THEN RAISE EXCEPTION 'Contrato RC78 de lideranca_nomeador divergente'; END IF;
END $verify$;
create or replace function genesis_private.lideranca_nomeador(campus uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select campus is not null and genesis_private.connect_pessoa() is not null
    and exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) and (
    genesis_private.pessoas_admin(campus)
    or public.meu_titular_united()
    or ((genesis_private.base_funcao(campus,'pastor_responsavel')
         or genesis_private.secretaria_nomeadora(genesis_private.connect_pessoa(),campus))
      and not genesis_private.modo_genesiano_ativo()
      and coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false)
      and exists(select 1 from auth.sessions s where s.user_id=auth.uid() and s.id::text=auth.jwt()->>'session_id'
        and (s.not_after is null or s.not_after>statement_timestamp()))))
$$;
-- (2) Contexto de Gestão do titular Master United sem papel legado (sem dependência circular).
DO $verify_sessao$
BEGIN
 IF (SELECT md5(prosrc) FROM pg_proc WHERE oid=to_regprocedure('genesis_private.sessao_elegivel_para_modo()'))
    IS DISTINCT FROM 'ec912b62e940c9122417c567a91065d7' THEN
   RAISE EXCEPTION 'Contrato RC78 de sessao_elegivel_para_modo divergente';
 END IF;
END $verify_sessao$;
create or replace function genesis_private.sessao_elegivel_para_modo() returns uuid
language sql stable security definer set search_path='' as $$
 select s.id
 from auth.sessions s join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
 where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
   and coalesce(auth.jwt()->>'aal','') in ('aal1','aal2')
   and (s.not_after is null or s.not_after>statement_timestamp())
   and (
     exists(select 1 from genesis_private.atribuicoes_acesso a
       where a.usuario_id=u.usuario_id and a.inicio_em<=statement_timestamp() and a.revogado_em is null
       and (a.escopo='global' or exists(select 1 from public.campus c where c.ativo and c.campus_id=a.campus_id)))
     or exists(select 1 from genesis_private.liderancas_eixo l
       left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
       left join public.campus c on c.campus_id=v.campus_id
       where l.pessoa_id=u.pessoa_id and l.inicio_em<=statement_timestamp()
       and (l.fim_em is null or l.fim_em>statement_timestamp())
       and (l.vinculo_local_id is null or (c.ativo and v.pessoa_id=u.pessoa_id and v.inicio_em<=statement_timestamp()
         and (v.fim_em is null or v.fim_em>statement_timestamp()))))
     or exists(select 1 from genesis_private.gc_liderancas l join genesis_private.gcs g using(gc_id)
       where l.pessoa_id=u.pessoa_id and l.inicio<=statement_timestamp() and l.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,g.campus_id))
     or exists(select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes p on p.id=c.supervisao
       where c.coordenador=u.pessoa_id and c.inicio<=statement_timestamp() and c.fim is null and p.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,c.campus_id))
     or exists(select 1 from genesis_private.gc_supervisoes p
       where u.pessoa_id in (p.pastor,p.supervisor) and p.inicio<=statement_timestamp() and p.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,p.campus_id))
     or exists(select 1 from genesis_private.comunicacao_equipe e
       where e.pessoa_id=u.pessoa_id and e.papel='lider' and e.fim is null
       and e.inicio<=statement_timestamp() and genesis_private.gc_genesiano(u.pessoa_id,e.campus_id))
     or exists(select 1 from genesis_private.connect_equipe e
       where e.pessoa_id=u.pessoa_id and e.fim_em is null and e.inicio_em<=statement_timestamp()
       and genesis_private.gc_genesiano(u.pessoa_id,e.campus_id))
     or exists(select 1 from genesis_private.ministerio_liderancas l
       where l.pessoa_id=u.pessoa_id and l.fim_em is null and l.inicio_em<=statement_timestamp()
       and genesis_private.gc_genesiano(u.pessoa_id,l.campus_id))
     or exists(select 1 from genesis_private.voluntario_designacoes a
       join genesis_private.voluntario_servicos v using(ocorrencia)
       where v.publicado and a.pessoa=u.pessoa_id
         and genesis_private.voluntario_elegivel(u.pessoa_id,v.campus_id,v.dia))
     or exists(select 1 from genesis_private.nomeacao_permissoes n join public.campus c using(campus_id)
       where n.pessoa_id=u.pessoa_id and n.revogado_em is null and n.inicio_em<=statement_timestamp() and c.ativo
         and genesis_private.secretaria_do_campus(u.pessoa_id,n.campus_id))
     or exists(select 1 from genesis_private.campus_responsaveis r join public.campus c using(campus_id)
       where r.pessoa_id=u.pessoa_id and r.funcao='pastor_responsavel' and r.fim_em is null
         and r.inicio_em<=statement_timestamp() and c.ativo and genesis_private.gc_genesiano(u.pessoa_id,r.campus_id))
     or exists(select 1 from pa_v02.titular_vigente v
       where v.usuario_id=u.usuario_id and v.auth_user_id=auth.uid()
         and exists(select 1 from pa_v02.state st where st.enabled))
   )
$$;
DO $acl$
BEGIN
 IF EXISTS(SELECT FROM pa_v02.delta_inaugural_origem o JOIN pg_proc p ON p.oid=o.objeto
           WHERE p.proacl::text IS DISTINCT FROM o.acl) THEN
   RAISE EXCEPTION 'ACL nativa alterada pelo delta';
 END IF;
 IF has_function_privilege('authenticated','genesis_private.sessao_elegivel_para_modo()','EXECUTE')
    OR has_function_privilege('anon','public.confirmar_ato_954415a()','EXECUTE')
    OR has_function_privilege('anon','public.meu_titular_united()','EXECUTE')
    OR has_function_privilege('authenticated','pa_v02.receber_designacao_inaugural(jsonb,bytea)','EXECUTE') THEN
   RAISE EXCEPTION 'ACL efetiva inesperada';
 END IF;
END $acl$;
COMMIT;
