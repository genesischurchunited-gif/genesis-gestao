-- Preparação privada. Requer o núcleo de Perfis, a guarda de sessão e o recibo já instalados.
BEGIN;
-- PREPARE resolve funções, colunas e tipos sem executar o ato nem gerar evento.
PREPARE pa_preflight_auditoria(uuid,jsonb) AS
 SELECT genesis_private.auditar('master_inaugural',$1,$2,'assignment',$1,NULL,NULL);
DEALLOCATE pa_preflight_auditoria;
PREPARE pa_preflight_sessao AS SELECT actor, session_id FROM pa_v02.bound_session();
DEALLOCATE pa_preflight_sessao;
PREPARE pa_preflight_revisao AS SELECT revision FROM pa_v02.state WHERE enabled;
DEALLOCATE pa_preflight_revisao;
PREPARE pa_preflight_prova AS SELECT assignment_id FROM pa_v02.prova_titular LIMIT 0;
DEALLOCATE pa_preflight_prova;
create table pa_v02.mandato_inaugural(ato text primary key check(ato='954415a'), operadora uuid not null, titular uuid not null, vence timestamptz not null, inicio timestamptz not null, sessao uuid not null, projeto text not null, evidencia bytea not null, revogado boolean not null, impedido boolean not null);
-- Digest fornecido pela custódia segregada. A instalação não inclui documentos.
create table pa_v02.custodia_inaugural(ato text primary key, digest bytea not null check(octet_length(digest)=32));
create function pa_v02.aplicar_ato_inaugural() returns uuid language plpgsql security definer set search_path='' as $$
declare perfil_master text; escopo_united text; sess record; m pa_v02.mandato_inaugural; rid uuid:=gen_random_uuid(); alvo uuid; revisao bigint;
begin
 select * into strict sess from pa_v02.bound_session();
 perform genesis_private.exigir_totp_recente();
 select * into m from pa_v02.mandato_inaugural where ato='954415a' for update;
 if not found or m.operadora=m.titular or m.operadora is distinct from auth.uid()
 or m.sessao is distinct from sess.session_id or m.projeto<>'parpcubvauslnoxszdis'
 or m.inicio>clock_timestamp() or m.vence<=clock_timestamp() or m.revogado or m.impedido
 or octet_length(m.evidencia)<>32 or not exists (
 select from pa_v02.custodia_inaugural c where c.ato=m.ato and c.digest=sha256(convert_to(
 jsonb_build_array(m.ato,m.projeto,m.operadora,m.titular,m.sessao,extract(epoch from m.inicio),extract(epoch from m.vence),encode(m.evidencia,'hex'))::text,'UTF8')) for share) then raise insufficient_privilege; end if;
 select usuario_id into strict alvo from genesis_private.usuarios where ativo and auth_user_id=m.titular for share;
 if alvo=sess.actor then raise insufficient_privilege; end if;
 select revision into strict revisao from pa_v02.state where enabled for update;
 select referencia_auditoria into rid from pa_v02.recibo_inaugural_homologa where ato=m.ato and operador_auth=m.operadora and beneficiario_auth=m.titular and sessao_operador=m.sessao;
 if found then return rid; end if;
 if exists(select from pa_v02.recibo_inaugural_homologa where ato=m.ato) then raise insufficient_privilege; end if;
 rid:=gen_random_uuid();
 if exists(select from pa_v02.assignment a join pa_v02.profile p on p.id=a.profile join pa_v02.scope s on s.id=a.scope where p.kind='master' and s.kind='united' and a.revoked is null) then raise insufficient_privilege; end if;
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
revoke all on function pa_v02.aplicar_ato_inaugural() from public;

ALTER TABLE pa_v02.mandato_inaugural ENABLE ROW LEVEL SECURITY;
ALTER TABLE pa_v02.custodia_inaugural ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pa_v02.mandato_inaugural, pa_v02.custodia_inaugural FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION pa_v02.aplicar_ato_inaugural() FROM PUBLIC, anon, authenticated, service_role;
COMMIT;
