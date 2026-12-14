-- Custódia e designação do ato inaugural 954415a (Master United · somente Homologa).
-- Quem executa: o Diretor, no SQL Editor do projeto Supabase de homologação, com a própria conta do painel.
-- Quando: logo depois que a operadora entrar no Gênesis | Gestão com e-mail e senha, em um único aparelho.
-- O que faz: identifica a única sessão ativa da operadora, registra o digest de custódia e a designação com validade de 30 min.
-- A sessão designada só concede com aal2: o botão exige o código TOTP da operadora no momento do clique.
-- Não concede nada. A concessão só ocorre quando a operadora clicar em "Confirmar ato inaugural 954415a".
-- Antes de executar, substitua APENAS os dois textos entre « ». Não salve este arquivo com os e-mails preenchidos.
BEGIN;
DO $custodia$
DECLARE
  e_operadora constant text := lower(trim('«e-mail da operadora»'));
  e_titular   constant text := lower(trim('«e-mail da conta pessoal do Diretor»'));
  op uuid; tit uuid; u_op uuid; u_tit uuid; p_op uuid; p_tit uuid; sess uuid;
  ini timestamptz := date_trunc('second', clock_timestamp());
  ven timestamptz;
  ev bytea; doc jsonb; dg bytea;
BEGIN
  ven := ini + interval '30 minutes';
  IF e_operadora LIKE '%«%' OR e_titular LIKE '%«%' THEN
    RAISE EXCEPTION 'Preencha os dois e-mails entre « » antes de executar';
  END IF;
  IF e_operadora = e_titular THEN RAISE EXCEPTION 'Operadora e titular devem ser pessoas distintas'; END IF;

  -- Pré-condições da instalação (2745131 + delta r1), sem concessão anterior.
  IF to_regclass('pa_v02.delta_inaugural_origem') IS NULL OR to_regclass('pa_v02.designacao_inaugural') IS NULL THEN
    RAISE EXCEPTION 'Delta r1 não instalado';
  END IF;
  IF EXISTS(SELECT FROM pa_v02.recibo_inaugural_homologa) OR EXISTS(SELECT FROM pa_v02.state WHERE enabled OR revision<>0)
     OR EXISTS(SELECT FROM pa_v02.mandato_inaugural) THEN
    RAISE EXCEPTION 'O ato 954415a já foi usado: nada a designar';
  END IF;

  -- Contas: uma por e-mail, ativas no Gênesis, pessoas distintas.
  SELECT id INTO op  FROM auth.users WHERE lower(email)=e_operadora AND deleted_at IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'Conta da operadora não encontrada'; END IF;
  SELECT id INTO tit FROM auth.users WHERE lower(email)=e_titular AND deleted_at IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'Conta do titular não encontrada'; END IF;
  SELECT usuario_id, pessoa_id INTO u_op, p_op FROM genesis_private.usuarios WHERE auth_user_id=op AND ativo;
  IF NOT FOUND THEN RAISE EXCEPTION 'Operadora sem cadastro ativo no Gênesis'; END IF;
  SELECT usuario_id, pessoa_id INTO u_tit, p_tit FROM genesis_private.usuarios WHERE auth_user_id=tit AND ativo;
  IF NOT FOUND THEN RAISE EXCEPTION 'Titular sem cadastro ativo no Gênesis'; END IF;
  IF op=tit OR u_op=u_tit OR p_op IS NOT DISTINCT FROM p_tit THEN
    RAISE EXCEPTION 'Operadora e titular devem ser pessoas distintas';
  END IF;
  IF NOT EXISTS(SELECT FROM auth.mfa_factors f WHERE f.user_id=op AND f.factor_type='totp' AND f.status='verified') THEN
    RAISE EXCEPTION 'Operadora sem 2FA (TOTP) verificado';
  END IF;

  -- Sessão da operadora: exatamente uma sessão ativa, aberta ou usada nos últimos 20 minutos.
  BEGIN
    SELECT s.id INTO STRICT sess FROM auth.sessions s
    WHERE s.user_id=op AND (s.not_after IS NULL OR s.not_after>now())
      AND greatest(s.created_at, s.updated_at, s.refreshed_at AT TIME ZONE 'UTC') > now()-interval '20 minutes';
  EXCEPTION
    WHEN no_data_found THEN RAISE EXCEPTION 'Operadora sem sessão recente: peça que entre no Gênesis | Gestão e repita';
    WHEN too_many_rows THEN RAISE EXCEPTION 'Operadora com mais de uma sessão: peça que clique em Sair e entre de novo em um só aparelho';
  END;

  -- Designação anterior não usada (vencida ou de outra sessão) é substituída; nunca há recibo nesse ponto.
  DELETE FROM pa_v02.designacao_inaugural WHERE ato='954415a';
  DELETE FROM pa_v02.custodia_inaugural WHERE ato='954415a';

  -- Evidência: vínculo do ato à decisão 954415a, ao projeto, às duas contas e à sessão designada.
  ev := sha256(convert_to(concat_ws('|','954415a','Autorizo só no Homologa','parpcubvauslnoxszdis',op,tit,sess,
          extract(epoch from ini)),'UTF8'));
  doc := jsonb_build_object('ato','954415a','projeto','parpcubvauslnoxszdis','operadora',op,'titular',tit,
          'sessao',sess,'inicio',ini,'vence',ven,'evidencia',to_jsonb(ev),'revogado',false,'impedido',false);
  dg := sha256(convert_to(jsonb_build_array('954415a','parpcubvauslnoxszdis',op,tit,sess,
          extract(epoch from ini),extract(epoch from ven),encode(ev,'hex'))::text,'UTF8'));

  INSERT INTO pa_v02.custodia_inaugural(ato,digest) VALUES('954415a',dg);
  PERFORM pa_v02.receber_designacao_inaugural(doc, dg);
END $custodia$;

-- Comprovante da custódia (sem dados pessoais). Guarde o print desta linha.
SELECT d.ato, d.inicio AS valida_desde, d.vence AS valida_ate, encode(c.digest,'hex') AS digest_custodia,
       (d.operadora<>d.titular) AS operadora_distinta, (NOT d.revogado AND NOT d.impedido) AS designacao_ativa
FROM pa_v02.designacao_inaugural d JOIN pa_v02.custodia_inaugural c USING(ato);
COMMIT;
