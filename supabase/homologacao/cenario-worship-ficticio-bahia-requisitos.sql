-- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207, item 1 · requisitos A05 §20 simulados SOMENTE para as nove fichas fictícias do
-- cenário oficial (worship-bahia-20261206), no marcador único genesis_private.registros_ficticios. Somente Homologa Bahia.
-- Termo do Genesiano: versão fictícia NUNCA publicada (publicado_em nulo): não é oferecida nem aceitável por ninguém
-- (trilha_minha e trilha_termo_assinar exigem termo publicado). Trilha e Gabinete: excepcionalidade fictícia marcada, porque o
-- currículo da Trilha não existe no Homologa e o Gabinete realizado exige pastor real. Nenhuma pessoa real é tocada.
-- Repetível: chaves únicas no marcador. Reversão: excluir-registros-ficticios.sql (inclui estas tabelas).
do $requisitos$
declare
  c constant text:='worship-bahia-20261206';
  b uuid; operador uuid; termo uuid; p uuid; v uuid; r record;
begin
  select campus_id into strict b from public.campus where codigo='bahia' and ativo;
  select registro_id into strict operador from genesis_private.registros_ficticios where cenario=c and chave='operador';
  if (select count(*) from genesis_private.registros_ficticios where cenario=c and tabela='public.pessoas')<>9 then
    raise exception 'Cenário oficial incompleto: rode cenario-worship-ficticio-bahia.sql antes.';
  end if;

  select registro_id into termo from genesis_private.registros_ficticios where cenario=c and chave='termo:genesiano';
  if termo is null then
    insert into genesis_private.termos_lgpd(versao,idioma,conteudo,finalidade,publicado_em)
      values('ficticio-'||c,'pt','TERMO FICTÍCIO DE HOMOLOGAÇÃO (TESTE). Sem validade institucional. Nunca publicar.','genesiano',null)
      returning termo_id into termo;
    insert into genesis_private.registros_ficticios values('genesis_private.termos_lgpd',termo,c,'termo:genesiano');
  end if;

  for r in select registro_id pessoa, chave from genesis_private.registros_ficticios where cenario=c and tabela='public.pessoas' loop
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave||':termo') then
      insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_por_usuario_id)
        values(r.pessoa,termo,r.pessoa,'propria_pessoa','digital',now(),operador) returning aceite_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.aceites_lgpd',v,c,r.chave||':termo');
    end if;
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave||':trilha') then
      insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por)
        values(b,r.pessoa,'trilha','Simulação fictícia do piloto Worship (DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207).',operador) returning excecao_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.trilha_excecoes',v,c,r.chave||':trilha');
    end if;
    if not exists(select 1 from genesis_private.registros_ficticios where cenario=c and chave=r.chave||':gabinete') then
      insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por)
        values(b,r.pessoa,'gabinete','Simulação fictícia do piloto Worship (DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207).',operador) returning excecao_id into v;
      insert into genesis_private.registros_ficticios values('genesis_private.trilha_excecoes',v,c,r.chave||':gabinete');
    end if;
  end loop;
end
$requisitos$;
