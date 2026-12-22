-- Relatório de estado do banco. Não altera dados nem esquema.
-- Uso: sudo -u postgres psql -d devlearning_teste -f supabase/testes/verificar_estado.sql
-- Todas as saídas são SELECTs, para aparecerem no retorno do psql.

\echo '== 1. Migrações aplicadas (verificadas pela presença de objetos) =='
select '0001_schema_inicial' as migracao,
       (select count(*) from information_schema.tables
         where table_schema = 'public' and table_name in ('aulas','user_roles','consumo_ia')) as objetos_encontrados,
       3 as objetos_esperados
union all
select '0002_entrega_competencias',
       (select count(*) from information_schema.tables
         where table_schema = 'public' and table_name in ('entrega_competencias','auditoria_entregas')),
       2;

\echo '== 2. Tabelas do esquema public =='
select table_name
  from information_schema.tables
 where table_schema = 'public' and table_type = 'BASE TABLE'
 order by table_name;

\echo '== 3. RLS habilitado por tabela =='
select c.relname as tabela, c.relrowsecurity as rls_ativo
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relkind = 'r'
 order by c.relname;

\echo '== 4. Políticas RLS =='
select tablename, policyname, cmd
  from pg_policies
 where schemaname = 'public'
 order by tablename, policyname;

\echo '== 5. Gatilhos em public =='
select event_object_table as tabela, trigger_name, action_timing, event_manipulation
  from information_schema.triggers
 where trigger_schema = 'public'
 order by event_object_table, trigger_name;

\echo '== 6. Índices de entrega_competencias e auditoria_entregas =='
select tablename, indexname
  from pg_indexes
 where schemaname = 'public' and tablename in ('entrega_competencias','auditoria_entregas')
 order by tablename, indexname;
