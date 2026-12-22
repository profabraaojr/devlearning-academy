-- Equivalente ao padrão do Supabase: papéis usam tabelas; RLS decide o que é visível.
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
