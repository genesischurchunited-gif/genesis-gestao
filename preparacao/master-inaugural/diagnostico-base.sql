-- Diagnóstico SOMENTE LEITURA da função pa_v02.aplicar_ato_inaugural() instalada pela base 2745131.
-- Quem executa: o Diretor, no SQL Editor do Homologa, ANTES do delta-r1.sql. Não altera nada. Não lê contas.
-- Resultado esperado para seguir: normalizado_confere = true. Se for false, PARE e me envie a linha inteira.
SELECT
  md5(p.prosrc)                                              AS md5_atual,          -- original do blob a5e286c: ddb1a44c32817c37a42719f4de6c6559
  md5(p.prosrc)='ddb1a44c32817c37a42719f4de6c6559'           AS identico_ao_blob,
  length(p.prosrc)                                           AS tamanho,            -- original: 2855
  (length(p.prosrc)-length(replace(p.prosrc,E'\r','')))      AS qtd_cr,             -- original: 0
  (length(p.prosrc)-length(replace(p.prosrc,E'\n','')))      AS qtd_lf,
  (SELECT count(*) FROM regexp_matches(p.prosrc,E'[ \t]+\r?\n','g')) AS linhas_com_espaco_final, -- original: 1
  md5(btrim(regexp_replace(replace(p.prosrc,E'\r\n',E'\n'),E'[ \t\r]+(\n|$)',E'\\1','g'),E' \t\r\n')) AS md5_normalizado,
  md5(btrim(regexp_replace(replace(p.prosrc,E'\r\n',E'\n'),E'[ \t\r]+(\n|$)',E'\\1','g'),E' \t\r\n'))
    ='663aa32ab2e32434f65312b97df4e417'                      AS normalizado_confere,
  p.prosecdef                                                AS security_definer,   -- original: true
  array_to_string(p.proconfig,',')                           AS configuracao,       -- original: search_path=""
  p.proacl::text                                             AS acl,                -- original: {postgres=X/postgres}
  (SELECT enabled::text||'/'||revision FROM pa_v02.state)    AS estado,             -- original: false/0
  to_regclass('pa_v02.delta_inaugural_origem') IS NOT NULL   AS delta_presente      -- antes do delta: false
FROM pg_proc p WHERE p.oid='pa_v02.aplicar_ato_inaugural()'::regprocedure;
