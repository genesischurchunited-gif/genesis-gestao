-- Correção da rc.3: a variável local 'janela' conflitava com a coluna homônima em connect_publico_limites (erro 42702 detectado pelo teste SQL).
create or replace function public.connect_publico_enviar(codigo_campus text, ficha jsonb) returns jsonb
language plpgsql volatile security definer set search_path='' as $$
declare
  c public.campus%rowtype; aviso genesis_private.termos_lgpd; id uuid; hora timestamptz:=date_trunc('hour',statement_timestamp());
  usados integer; campus_total integer; hoje date; nascimento_local date; menor boolean;
  nome_normal text:=regexp_replace(btrim(coalesce(ficha->>'nome','')),'[[:space:]]+',' ','g');
  cel text:=regexp_replace(coalesce(ficha->>'telefone',''),'[^0-9]','','g');
  canal text:=coalesce(ficha->>'origem','recepcao');
  resposta constant jsonb:=jsonb_build_object('recebido',true);
begin
  select * into c from public.campus x where x.codigo=codigo_campus and x.ativo;
  if not found or not coalesce((select p.ativo from genesis_private.connect_publico p where p.campus_id=c.campus_id),false) then
    raise exception 'Cadastro indisponível neste campus' using errcode='42501';
  end if;
  aviso:=genesis_private.connect_aviso(c.campus_id);
  if aviso.termo_id is null then raise exception 'Cadastro indisponível neste campus' using errcode='42501'; end if;
  -- Campo invisível preenchido por robôs: resposta neutra, nada é gravado.
  if coalesce(ficha->>'site','')<>'' then return resposta; end if;

  -- Limites: 6 envios por hora por rede e campus; 300 por hora por campus. Registros antigos são descartados.
  delete from genesis_private.connect_publico_limites l where l.janela<statement_timestamp()-interval '2 days';
  insert into genesis_private.connect_publico_limites as l(chave,janela)
    values(sha256(convert_to(genesis_private.connect_rede()||'|'||c.campus_id||'|'||current_date,'UTF8')),hora)
    on conflict (chave,janela) do update set total=l.total+1 returning l.total into usados;
  insert into genesis_private.connect_publico_limites as l(chave,janela)
    values(sha256(convert_to('campus|'||c.campus_id,'UTF8')),hora)
    on conflict (chave,janela) do update set total=l.total+1 returning l.total into campus_total;
  if usados>6 or campus_total>300 then
    raise exception 'Muitos envios em sequência. Tente novamente mais tarde.' using errcode='54000';
  end if;

  hoje:=(statement_timestamp() at time zone c.fuso_iana)::date;
  begin nascimento_local:=(ficha->>'nascimento')::date; exception when others then nascimento_local:=null; end;
  if char_length(nome_normal) not between 3 and 160 or nome_normal !~ '[[:alpha:]].*[[:space:]].*[[:alpha:]]'
    or coalesce(ficha->>'sexo','') not in ('masculino','feminino')
    or nascimento_local is null or nascimento_local<date '1900-01-01' or nascimento_local>hoje
    or cel !~ '^[0-9]{8,15}$'
    or char_length(btrim(coalesce(ficha->>'cidade',''))) not between 1 and 100
    or char_length(btrim(coalesce(ficha->>'bairro',''))) not between 1 and 100
    or jsonb_typeof(ficha->'primeira_visita') is distinct from 'boolean'
    or coalesce(ficha->>'classificacao','') not in ('novo_convertido','filho_prodigo','visitante','nao_enturmado')
    or coalesce(ficha->>'intencao','') not in ('integrar','visitando','indeciso')
    or canal not in ('recepcao','sala_pastoral','connect','outro')
    or char_length(coalesce(ficha->>'celebracao',''))>80 then
    raise exception 'Confira os dados informados' using errcode='22023';
  end if;
  if (ficha->>'aviso')::uuid is distinct from aviso.termo_id or (ficha->>'ciente') is distinct from 'true' then
    raise exception 'Confirme a leitura do aviso de privacidade vigente' using errcode='22023';
  end if;
  menor:=nascimento_local>(hoje-interval '18 years')::date;
  if menor and (ficha->>'responsavel_ciente') is distinct from 'true' then
    raise exception 'Para menores de 18 anos, confirme a ciência do responsável legal' using errcode='22023';
  end if;

  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
  values(c.campus_id,nome_normal,ficha->>'sexo',nascimento_local,cel,btrim(ficha->>'cidade'),btrim(ficha->>'bairro'),
    ficha->>'classificacao',ficha->>'intencao')
  on conflict (campus_id,lower(nome),nascimento,telefone) do nothing returning contato_id into id;
  if id is null then
    -- Retorno: preserva identidade e histórico; não sobrescreve dados revisados pela equipe.
    select x.contato_id into strict id from genesis_private.connect_contatos x where x.campus_id=c.campus_id
      and lower(x.nome)=lower(nome_normal) and x.nascimento=nascimento_local and x.telefone=cel;
  end if;
  insert into genesis_private.connect_historico(contato_id,tipo,autor,dados)
  values(id,'acolhimento',null,jsonb_strip_nulls(jsonb_build_object('canal',canal,'autoatendimento',true,
    'primeira_visita',ficha->'primeira_visita','classificacao_informada',ficha->>'classificacao',
    'intencao_informada',ficha->>'intencao','celebracao',nullif(btrim(ficha->>'celebracao'),''),
    'aviso',aviso.termo_id,'aviso_versao',aviso.versao,'menor',menor,
    'responsavel_ciente',case when menor then true end)));
  -- Sem ator autenticado: o rastro é o evento de acolhimento com autoatendimento=true e autor nulo (não se inventa operador).
  return resposta;
end $$;
