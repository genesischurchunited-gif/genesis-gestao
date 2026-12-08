-- Reversão da migração 20261208151622 (natureza dos ministérios de Adoração & Presença), somente no Homologa, em transação.
-- Devolve tipo nulo aos seis componentes ativos do eixo, como estavam antes (todos sem tipo).
begin;
update public.componentes_institucionais c set tipo = null
  from public.eixos e
 where e.eixo_id = c.eixo_id and e.codigo = 'adoracao' and c.ativo and c.tipo = 'ministerio'
   and c.codigo in ('worship_vocal','worship_instrumental','arte','danca','teatro','intercessao');
delete from supabase_migrations.schema_migrations where version = '20261208151622';
commit;
