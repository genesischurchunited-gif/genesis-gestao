-- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207 item 3 · revogação seletiva das contas temporárias de teste do Homologa.
-- Remove o login (auth.users, identidades e sessões em cascata) e a credencial; desativa o usuário interno e preserva
-- o histórico que ele gerou (auditoria, escalas, ensaios). Só atua em registros marcados no cenário. Repetível.
do $revogar$
declare
  c constant text:='worship-bahia-20261206';
  n_contas bigint; n_usuarios bigint;
begin
  update genesis_private.usuarios u set ativo=false
    from genesis_private.registros_ficticios r
    where r.cenario=c and r.tabela='genesis_private.usuarios' and r.chave like 'conta:%' and u.usuario_id=r.registro_id and u.ativo;
  get diagnostics n_usuarios=row_count;
  delete from auth.users x using genesis_private.registros_ficticios r
    where r.cenario=c and r.tabela='auth.users' and x.id=r.registro_id;
  get diagnostics n_contas=row_count;
  delete from genesis_private.registros_ficticios r where r.cenario=c
    and r.tabela in ('auth.users','genesis_private.contas_teste_credenciais')
    and not exists(select 1 from auth.users x where x.id=r.registro_id);
  raise notice 'Cenário %: % conta(s) revogada(s); % usuário(s) desativado(s); histórico preservado.', c, n_contas, n_usuarios;
end
$revogar$;
