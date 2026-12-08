-- Decisão do Diretor em 08/12/2026 (sessão Claude, "Go" sobre a recomendação 1 de CLAUDE-WORSHIP-PILOTO-PASSAGEM-20261208):
-- reabrir a liderança FICTÍCIA compartilhada de Lucas Teste (Vocal) e Ed Teste (Instrumental) no Homologa Bahia, encerrada em 07/12.
-- Compartilhada não homologa repertório; a principal real do Vocal fica intocada. Nova linha (o histórico encerrado é preservado),
-- marcada em registros_ficticios; removida pelo roteiro excluir-registros-ficticios.sql. Repetível: não duplica se já vigente.
do $reabrir$
declare
  c constant text:='worship-bahia-20261206';
  b uuid; operador uuid; p uuid; comp uuid; v uuid; r record;
begin
  select campus_id into strict b from public.campus where codigo='bahia' and ativo;
  select registro_id into strict operador from genesis_private.registros_ficticios where cenario=c and chave='operador';
  for r in select * from (values ('Lucas Teste','worship_vocal','lider:vocal:reaberta-20261208'),
                                 ('Ed Teste','worship_instrumental','lider:instrumental:reaberta-20261208')) t(nome,codigo,chave) loop
    select registro_id into strict p from genesis_private.registros_ficticios where cenario=c and chave='pessoa:'||r.nome;
    select componente_id into strict comp from public.componentes_institucionais where codigo=r.codigo and ativo;
    if exists(select 1 from genesis_private.ministerio_liderancas where campus_id=b and componente_id=comp and pessoa_id=p and fim_em is null) then continue; end if;
    insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values(b,comp,p,operador,'compartilhada')
      returning designacao_id into v;
    insert into genesis_private.registros_ficticios values('genesis_private.ministerio_liderancas',v,c,r.chave);
  end loop;
end
$reabrir$;
