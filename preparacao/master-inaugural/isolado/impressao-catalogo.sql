-- Impressão digital do catálogo (funções, ACL, tabelas, colunas, visões, gatilhos, políticas) e dos dados pa_v02.
select 'F|'||p.oid::regprocedure::text||'|'||md5(p.prosrc)||'|'||coalesce(p.proacl::text,'')||'|'||p.prosecdef||'|'||coalesce(array_to_string(p.proconfig,','),'')
 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname in ('public','genesis_private','pa_v02')
union all select 'R|'||c.oid::regclass::text||'|'||c.relkind::text||'|'||coalesce(c.relacl::text,'')||'|'||c.relrowsecurity::text
 from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname in ('public','genesis_private','pa_v02') and c.relkind in ('r','v','m','S')
union all select 'C|'||a.attrelid::regclass::text||'|'||a.attname||'|'||format_type(a.atttypid,a.atttypmod)
 from pg_attribute a join pg_class c on c.oid=a.attrelid join pg_namespace n on n.oid=c.relnamespace
 where n.nspname='pa_v02' and a.attnum>0 and not a.attisdropped
union all select 'V|'||c.oid::regclass::text||'|'||md5(pg_get_viewdef(c.oid)) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname in ('pa_v02','public','genesis_private') and c.relkind='v'
union all select 'T|'||t.tgrelid::regclass::text||'|'||t.tgname||'|'||md5(pg_get_triggerdef(t.oid)) from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where not t.tgisinternal and n.nspname in ('pa_v02','genesis_private','public')
union all select 'P|'||schemaname||'.'||tablename||'|'||policyname||'|'||md5(coalesce(qual,'')||coalesce(with_check,'')) from pg_policies where schemaname in ('pa_v02','genesis_private','public')
union all select 'D|state|'||enabled||'|'||revision from pa_v02.state
union all select 'D|custodia|'||count(*) from pa_v02.custodia_inaugural
union all select 'D|controle|'||(select count(*) from pa_v02.controle_titular)
order by 1;
