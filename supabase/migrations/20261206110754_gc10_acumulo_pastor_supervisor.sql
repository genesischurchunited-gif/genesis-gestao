-- GC10 · DIR-GC-ACUMULO-SUPERVISAO-PASTOR-20261206: a mesma ficha pode ser Pastor responsável e Supervisor.
-- Diagnóstico: gc_estrutura_salvar e gc_supervisoes não impedem o acúmulo (teste integrado com o mesmo ID aceito).
-- A restrição efetiva é o requisito próprio do Supervisor (18 anos comprovados no Cadastro Único), que o Pastor não tem;
-- sem data de nascimento registrada, a mensagem genérica parecia recusar o acúmulo. Regras inalteradas: a função apenas
-- distingue as causas (vínculo/situação, data de nascimento ausente, menor de 18). Guardas, auditoria e idempotência preservadas.
-- Reversão: recriar public.gc_estrutura_salvar(uuid,uuid,text,jsonb) a partir da definição anterior (migração 20261203185258_promocao_0_5_0).

create or replace function public.gc_estrutura_salvar(op uuid, campus_alvo uuid, acao text, dados jsonb)
returns uuid language plpgsql security definer set search_path to '' as $function$
declare id uuid; dono uuid:=(dados->>'pessoa')::uuid; pastor_id uuid:=(dados->>'pastor')::uuid;
 grupo uuid:=(dados->>'grupo')::uuid; pai uuid:=(dados->>'pai')::uuid; cmd jsonb:=jsonb_build_array(campus_alvo,acao,dados);
 papel text:=case acao when 'supervisao' then 'Supervisor' when 'coordenacao' then 'Coordenador' else 'Liderança' end;
 nasc date;
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Organização de GCs indisponível' using errcode='42501';
 end if;
 id:=genesis_private.iniciar('gc_estrutura_salvar',op,cmd);
 if id is not null then return id; end if;
 if acao in ('supervisao','coordenacao','lider') then
   if not genesis_private.gc_genesiano(dono,campus_alvo) then
     raise exception '%: a pessoa precisa ser genesiana com vínculo ativo neste campus', papel using errcode='22023';
   end if;
   select p.nascimento into nasc from genesis_private.cadastro_pessoal p where p.pessoa_id=dono;
   if nasc is null then
     raise exception '%: registre a data de nascimento no Cadastro Único para comprovar 18 anos', papel using errcode='22023';
   end if;
   if nasc>current_date-interval '18 years' then
     raise exception '%: a pessoa precisa ter 18 anos', papel using errcode='22023';
   end if;
 end if;
 if acao in ('grupo','lider','retirar_lider') and
    not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo) then
   raise exception 'GC indisponível neste campus' using errcode='22023';
 end if;
 case acao
 when 'supervisao' then
  if not genesis_private.gc_genesiano(pastor_id,campus_alvo) then raise exception 'Pastor sem vínculo no campus' using errcode='22023'; end if;
  insert into genesis_private.gc_supervisoes(campus_id,nome,pastor,supervisor)
  values(campus_alvo,btrim(dados->>'nome'),pastor_id,dono) returning gc_supervisoes.id into id;
 when 'coordenacao' then
  insert into genesis_private.gc_coordenacoes(campus_id,supervisao,nome,coordenador)
  select campus_alvo,s.id,btrim(dados->>'nome'),dono from genesis_private.gc_supervisoes s where s.id=pai and s.campus_id=campus_alvo and s.fim is null
  returning gc_coordenacoes.id into id;
 when 'grupo' then
  if not exists(select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes s on s.id=c.supervisao
    where c.id=pai and c.campus_id=campus_alvo and c.fim is null and s.fim is null) then
   raise exception 'Coordenação indisponível' using errcode='22023';
  end if;
  update genesis_private.gc_estrutura_grupos e set fim=statement_timestamp() where e.gc_id=grupo and e.fim is null;
  insert into genesis_private.gc_estrutura_grupos(gc_id,coordenacao) values(grupo,pai) returning gc_estrutura_grupos.id into id;
 when 'lider' then
  insert into genesis_private.gc_liderancas(gc_id,pessoa_id) values(grupo,dono) returning gc_liderancas.id into id;
 when 'retirar_lider' then
  update genesis_private.gc_liderancas l set fim=statement_timestamp()
   where l.gc_id=grupo and l.pessoa_id=dono and l.fim is null returning l.id into id;
 when 'encerrar_coordenacao' then
  if exists(select 1 from genesis_private.gc_estrutura_grupos e where e.coordenacao=pai and e.fim is null) then
    raise exception 'Transfira os GCs antes de encerrar a coordenação' using errcode='22023';
  end if;
  update genesis_private.gc_coordenacoes c set fim=statement_timestamp() where c.id=pai and c.campus_id=campus_alvo and c.fim is null returning c.id into id;
 when 'encerrar_supervisao' then
  if exists(select 1 from genesis_private.gc_coordenacoes c where c.supervisao=pai and c.fim is null) then
    raise exception 'Encerre as coordenações antes de encerrar a supervisão' using errcode='22023';
  end if;
  update genesis_private.gc_supervisoes s set fim=statement_timestamp() where s.id=pai and s.campus_id=campus_alvo and s.fim is null returning s.id into id;
 else raise exception 'Ação inválida' using errcode='22023';
 end case;
 if id is null then raise exception 'Atribuição indisponível' using errcode='22023'; end if;
 perform genesis_private.auditar('gc_estrutura_salvar',op,cmd,'estrutura_gc',id,campus_alvo,null);
 return id;
end;
$function$;
