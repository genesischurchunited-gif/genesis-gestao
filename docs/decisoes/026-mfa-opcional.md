# Complemento 26 — MFA não obrigatório
29/11/2026
Por solicitação expressa do usuário, retirar a exigência do segundo fator inclusive para Master United. Substitui as exigências de MFA anteriores. Login com e-mail e senha; segundo fator não exigido nesta versão. Autorização continua dependente do usuário ativo, papel, escopo e sessão válida nas operações privilegiadas. A retirada reduz proteção contra comprometimento de senha. Não altera a confirmação por senha nas assinaturas de documentos.

Migração aplicada: permitir_acesso_sem_mfa_obrigatorio.

```sql
CREATE OR REPLACE FUNCTION genesis_private.permite(acao text, alvo uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
select exists (
 select 1 from genesis_private.atribuicoes_acesso a
 where a.usuario_id=genesis_private.ator() and a.revogado_em is null
 and a.inicio_em <= statement_timestamp()
 and (alvo is null or exists(select 1 from public.campus c where c.campus_id=alvo and c.ativo))
 and ((acao='catalogo' and alvo is null) or a.escopo='global' or (alvo=a.campus_id and exists(select 1 from public.campus c where c.campus_id=a.campus_id and c.ativo)))
 and case acao
 when 'catalogo' then alvo is not null or a.escopo='global' or exists(select 1 from public.campus c where c.campus_id=a.campus_id and c.ativo)
 when 'ler' then a.papel in ('visualizador','operador','admin_campus','united_gestao','united_leitura')
 when 'escrever' then a.papel in ('operador','admin_campus','united_gestao')
 when 'gestao' then a.papel='united_gestao'
 when 'acessos' then a.papel='united_acessos'
 when 'auditar' then a.papel='auditor'
 else false end
 and (acao not in ('gestao','acessos','auditar') or (
 coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false) and exists (
 select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id'
 and s.user_id=auth.uid() and (s.not_after is null or s.not_after>statement_timestamp())
 )))
)
$function$;
```

Não altera contas, fatores previamente inscritos, ou permissões individuais.
