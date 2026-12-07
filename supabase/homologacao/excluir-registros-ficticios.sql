-- DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206 · exclusão seletiva dos registros marcados TESTE/FICTÍCIO de um cenário.
-- Serve de reversão do cenário e de ensaio da migração seletiva (o que está marcado não é levado). Somente Homologa.
-- Antes de apagar, verifica derivados não marcados (ex.: escalas, ensaios, auditoria criados na vistoria com fichas fictícias):
-- se houver, ABORTA e lista; nada real é tocado. Ajuste o cenário na linha abaixo.
do $excluir$
declare
  c constant text:='worship-bahia-20261206';
  ordem constant text[]:=array['genesis_private.escala_designacoes','genesis_private.ministerio_liderancas','genesis_private.atribuicoes_acesso',
    'genesis_private.ministerio_vinculo_funcoes','genesis_private.ministerio_vinculos','genesis_private.comunicacao_equipe',
    'genesis_private.funcoes_ministeriais','genesis_private.trilha_excecoes','genesis_private.aceites_lgpd','genesis_private.termos_lgpd',
    'genesis_private.cadastro_pessoal','genesis_private.batismos','genesis_private.historico_situacao_eclesiastica',
    'genesis_private.vinculos_pessoa_campus','genesis_private.usuarios','public.pessoas','genesis_private.contas_teste_credenciais','auth.users'];
  t text; chave_pk text; n bigint; total bigint:=0;
begin
  if exists(select 1 from genesis_private.registros_ficticios where cenario=c and tabela<>all(ordem)) then
    raise exception 'Cenário % tem tabela marcada fora da ordem conhecida; revise antes de excluir.', c;
  end if;
  foreach t in array ordem loop
    select a.attname into chave_pk from pg_index i join pg_attribute a on a.attrelid=i.indrelid and a.attnum=i.indkey[0]
      where i.indrelid=t::regclass and i.indisprimary;
    execute format('delete from %s x using genesis_private.registros_ficticios r where r.cenario=$1 and r.tabela=$2 and x.%I=r.registro_id', t, chave_pk)
      using c, t;
    get diagnostics n=row_count; total:=total+n;
    raise notice '% : % registro(s) fictício(s) excluído(s)', t, n;
  end loop;
  delete from genesis_private.registros_ficticios where cenario=c;
  raise notice 'Cenário %: % registro(s) excluído(s); marcas removidas.', c, total;
exception when foreign_key_violation then
  raise exception 'Derivado não marcado referencia registro fictício (%). Nada foi excluído; marque ou trate o derivado antes.', sqlerrm;
end
$excluir$;
