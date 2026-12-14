-- Conferência da concessão do ato inaugural 954415a. Somente leitura.
-- Quem executa: o Diretor, no SQL Editor do Supabase de homologação, depois do clique da operadora.
-- Substitua apenas o texto entre « » pelo e-mail da própria conta pessoal. Não salve o arquivo preenchido.
-- Resultado esperado: uma única linha com todas as colunas booleanas = true.
WITH alvo AS (
  SELECT id FROM auth.users WHERE lower(email)=lower(trim('«e-mail da conta pessoal do Diretor»')) AND deleted_at IS NULL
), r AS (
  SELECT * FROM pa_v02.recibo_inaugural_homologa WHERE ato='954415a'
)
SELECT
  (SELECT count(*) FROM r)=1                                                          AS recibo_unico,
  EXISTS(SELECT FROM r JOIN alvo ON alvo.id=r.beneficiario_auth)                      AS recibo_e_da_minha_conta,
  EXISTS(SELECT FROM r WHERE r.operador_auth<>r.beneficiario_auth)                     AS operadora_distinta,
  (SELECT count(*) FROM pa_v02.titular_vigente)=1                                      AS um_unico_titular,
  EXISTS(SELECT FROM pa_v02.titular_vigente v JOIN alvo ON alvo.id=v.auth_user_id
         JOIN r ON r.referencia_auditoria=v.assignment_id)                             AS minha_conta_e_master_united,
  EXISTS(SELECT FROM r JOIN pa_v02.journal j ON j.op=r.referencia_auditoria
         JOIN genesis_private.eventos_auditoria e ON e.operacao_id=j.op AND e.ator_usuario_id=j.actor
         WHERE e.acao='master_inaugural' AND e.registro_id=r.referencia_auditoria)     AS auditoria_registrada,
  (SELECT enabled AND revision=1 FROM pa_v02.state)                                    AS estado_revisao_1,
  (SELECT registrado_em FROM r)                                                        AS registrado_em;
