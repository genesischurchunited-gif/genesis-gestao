-- Reversão transacional SOMENTE do delta inaugural (40a02e2 + r1), antes de qualquer concessão.
-- Preserva integralmente a instalação inativa 2745131 (tabelas, visões, gatilhos, custódia e registros).
-- Recusa se o caminho inaugural já foi usado. Não apaga evidência: designacao_inaugural com linhas é mantida.
BEGIN;
DO $usado$
BEGIN
 IF to_regclass('pa_v02.delta_inaugural_origem') IS NULL THEN
   RAISE EXCEPTION 'Delta r1 não instalado: nada a reverter';
 END IF;
 IF EXISTS(SELECT FROM pa_v02.recibo_inaugural_homologa)
    OR EXISTS(SELECT FROM pa_v02.state WHERE enabled OR revision<>0)
    OR EXISTS(SELECT FROM pa_v02.assignment) OR EXISTS(SELECT FROM pa_v02.canonical_origin)
    OR EXISTS(SELECT FROM pa_v02.prova_titular) OR EXISTS(SELECT FROM pa_v02.journal)
    OR EXISTS(SELECT FROM pa_v02.mandato_inaugural) THEN
   RAISE EXCEPTION 'Caminho inaugural já usado: reversão do delta recusada (use o encerramento)';
 END IF;
 IF (SELECT count(*) FROM pa_v02.delta_inaugural_origem)<>3 THEN
   RAISE EXCEPTION 'Retrato de origem incompleto';
 END IF;
END $usado$;

-- Remove primeiro os pontos de entrada do aplicativo.
DROP FUNCTION public.confirmar_ato_954415a() RESTRICT;

-- Restaura as três funções nativas exatamente como estavam (definição integral; a ACL é preservada pelo REPLACE).
DO $restaurar$
DECLARE o record;
BEGIN
 FOR o IN SELECT definicao FROM pa_v02.delta_inaugural_origem LOOP
   EXECUTE o.definicao;
 END LOOP;
END $restaurar$;

-- Depois da restauração, nenhuma função nativa referencia meu_titular_united.
DROP FUNCTION public.meu_titular_united() RESTRICT;
DROP FUNCTION pa_v02.sessao_inaugural() RESTRICT;
DROP FUNCTION pa_v02.receber_designacao_inaugural(jsonb,bytea) RESTRICT;

DO $conferir$
DECLARE o record;
BEGIN
 FOR o IN SELECT d.objeto, d.fonte_md5, d.acl, md5(p.prosrc) atual_md5, p.proacl::text atual_acl
          FROM pa_v02.delta_inaugural_origem d JOIN pg_proc p ON p.oid=d.objeto LOOP
   IF o.atual_md5<>o.fonte_md5 OR o.atual_acl IS DISTINCT FROM o.acl THEN
     RAISE EXCEPTION 'Restauração divergente em %', o.objeto;
   END IF;
 END LOOP;
 IF (SELECT count(*) FROM pa_v02.delta_inaugural_origem d JOIN pg_proc p ON p.oid=d.objeto)<>3 THEN
   RAISE EXCEPTION 'Função nativa ausente após restauração';
 END IF;
 -- Mantém a designação como evidência se houver linhas; tabela vazia é removida.
 IF NOT EXISTS(SELECT FROM pa_v02.designacao_inaugural) THEN
   EXECUTE 'DROP TABLE pa_v02.designacao_inaugural RESTRICT';
 ELSE
   RAISE NOTICE 'designacao_inaugural mantida como evidência (% linha)', (SELECT count(*) FROM pa_v02.designacao_inaugural);
 END IF;
END $conferir$;
DROP TABLE pa_v02.delta_inaugural_origem RESTRICT;

DO $fim$
BEGIN
 IF to_regprocedure('public.confirmar_ato_954415a()') IS NOT NULL
    OR to_regprocedure('public.meu_titular_united()') IS NOT NULL
    OR to_regprocedure('pa_v02.sessao_inaugural()') IS NOT NULL
    OR to_regprocedure('pa_v02.receber_designacao_inaugural(jsonb,bytea)') IS NOT NULL
    OR md5((SELECT prosrc FROM pg_proc WHERE oid='genesis_private.sessao_elegivel_para_modo()'::regprocedure))<>'ec912b62e940c9122417c567a91065d7'
    OR md5((SELECT prosrc FROM pg_proc WHERE oid='genesis_private.lideranca_nomeador(uuid)'::regprocedure))<>'654dbda64344c015e0a95b62ac5dcb21'
    OR (SELECT md5(btrim(regexp_replace(replace(prosrc,E'\r\n',E'\n'),E'[ \t\r]+(\n|$)',E'\\1','g'),E' \t\r\n')) FROM pg_proc WHERE oid='pa_v02.aplicar_ato_inaugural()'::regprocedure)<>'663aa32ab2e32434f65312b97df4e417'
    OR to_regclass('pa_v02.custodia_inaugural') IS NULL OR to_regclass('pa_v02.titular_vigente') IS NULL THEN
   RAISE EXCEPTION 'Estado pós-reversão inesperado';
 END IF;
 RAISE NOTICE 'REVERSAO_DELTA_OK';
END $fim$;
COMMIT;
