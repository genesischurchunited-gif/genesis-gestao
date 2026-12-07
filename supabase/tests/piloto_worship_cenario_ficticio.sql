-- Cenário fictício do piloto Worship (homologação). Não grava nada: termina com exceção proposital "REVERSAO_OK".
-- Confere requisitos A05 §20 das nove pessoas, termo não publicado, idempotência e o ensaio de reversão completo.
do $t$
declare r jsonb; s jsonb; campus uuid; x record; reais int;
begin
  select campus_id into campus from public.campus where codigo='bahia';
  select count(*) into reais from public.pessoas where not genesis_private.pessoa_ficticia(pessoa_id);
  for x in select d.chave, d.registro_id p from genesis_private.dados_ficticios d where d.tabela='pessoas' and d.chave<>'operador' loop
    s:=genesis_private.trilha_situacao(x.p,null,campus);
    assert genesis_private.gc_genesiano(x.p,campus),'genesiano '||x.chave;
    assert (s->>'termo')::boolean and (s->>'excecao_trilha')::boolean and (s->>'dispensa_gabinete')::boolean,'requisitos '||x.chave;
    assert exists(select 1 from genesis_private.batismos b where b.pessoa_id=x.p),'batismo '||x.chave;
  end loop;
  assert not exists(select 1 from genesis_private.termos_lgpd t where t.versao='ficticio-worship-bahia' and t.publicado_em is not null),'termo não publicado';
  r:=genesis_private.cenario_worship_bahia_aplicar();
  assert (r->>'registros_antes')=(r->>'registros_depois') and (r->>'registros_depois')::int=93,'idempotente';
  r:=genesis_private.cenario_ficticio_remover('worship_bahia');
  assert not exists(select 1 from genesis_private.dados_ficticios),'marcador vazio';
  assert (select count(*) from public.pessoas)=reais,'só reais permanecem';
  assert not exists(select 1 from genesis_private.termos_lgpd where versao='ficticio-worship-bahia'),'termo removido';
  raise exception 'REVERSAO_OK reais=% remover=%', reais, r;
end $t$;
