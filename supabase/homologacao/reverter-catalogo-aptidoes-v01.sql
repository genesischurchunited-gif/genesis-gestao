-- Reversão operacional: manter catálogo, seleções e compatibilidade de fichas pendentes.
begin;
do $patch$
declare
  assinatura regprocedure := to_regprocedure('public.config_autocadastro(text,text)');
  definicao text := pg_get_functiondef(assinatura);
  ativo constant text := $ativo$'pais',c.pais,'aptidoes_catalogo',public.catalogo_aptidoes(),'termos',$ativo$;
  anterior constant text := $anterior$'pais',c.pais,'termos',$anterior$;
begin
  if definicao is null then raise exception 'Configuração do autocadastro ausente'; end if;
  if length(definicao)-length(replace(definicao,ativo,''))=length(ativo) then
    execute replace(definicao,ativo,anterior);
  elsif strpos(definicao,ativo)>0 or strpos(definicao,anterior)=0 then
    raise exception 'Contrato da configuração não reconhecido para reversão';
  end if;
end $patch$;
revoke execute on function public.catalogo_aptidoes(), public.minhas_aptidoes(),
  public.salvar_minhas_aptidoes(uuid,jsonb,jsonb) from public, anon, authenticated;
commit;
