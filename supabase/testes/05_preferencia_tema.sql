-- Testes da preferência de tema no perfil (migração 0003).
-- Usuários e papéis vêm de 02_dados_e_testes.sql:
--   aluno A  = a0000000-0000-0000-0000-000000000001
--   aluno B  = a0000000-0000-0000-0000-000000000006
--   admin    = a0000000-0000-0000-0000-000000000004

do $$
declare v text;
begin
  select theme_preference into v from public.profiles where id = 'a0000000-0000-0000-0000-000000000001';
  if v = 'system' then raise notice 'PASS Perfil existente recebe padrão system';
  else raise notice 'FALHA Perfil existente com valor % (esperado system)', v; end if;
end $$;

do $$
declare v text;
begin
  insert into auth.users (id, email, raw_user_meta_data)
    values ('a0000000-0000-0000-0000-000000000007', 'novo.tema@teste', '{"nome":"Novo Tema"}');
  select theme_preference into v from public.profiles where id = 'a0000000-0000-0000-0000-000000000007';
  if v = 'system' then raise notice 'PASS Perfil criado pelo gatilho recebe padrão system';
  else raise notice 'FALHA Perfil novo com valor % (esperado system)', v; end if;
end $$;

do $$
begin
  begin
    update public.profiles set theme_preference = 'escuro' where id = 'a0000000-0000-0000-0000-000000000001';
    raise notice 'FALHA CHECK aceitou valor fora da lista';
  exception when check_violation then
    raise notice 'PASS (erro esperado) CHECK recusa valor fora da lista (escuro)';
  end;
end $$;

-- Usuário altera a própria preferência
select teste('Aluno A altera a própria preferência para dark',
  'a0000000-0000-0000-0000-000000000001',
  $c$update public.profiles set theme_preference = 'dark' where id = 'a0000000-0000-0000-0000-000000000001'$c$,
  null, 1);

select teste('Aluno A não grava valor fora da lista',
  'a0000000-0000-0000-0000-000000000001',
  $c$update public.profiles set theme_preference = 'escuro' where id = 'a0000000-0000-0000-0000-000000000001'$c$,
  'profiles_theme_preference_check');

select teste('Aluno A lê a própria preferência',
  'a0000000-0000-0000-0000-000000000001',
  $c$select theme_preference from public.profiles where id = 'a0000000-0000-0000-0000-000000000001'$c$,
  null, 1);

-- Isolamento entre usuários
select teste('Aluno A não lê a preferência do aluno B',
  'a0000000-0000-0000-0000-000000000001',
  $c$select theme_preference from public.profiles where id = 'a0000000-0000-0000-0000-000000000006'$c$,
  null, 0);

select teste('Aluno A não altera a preferência do aluno B',
  'a0000000-0000-0000-0000-000000000001',
  $c$update public.profiles set theme_preference = 'light' where id = 'a0000000-0000-0000-0000-000000000006'$c$,
  null, 0);

do $$
declare v text;
begin
  select theme_preference into v from public.profiles where id = 'a0000000-0000-0000-0000-000000000006';
  if v = 'system' then raise notice 'PASS Preferência do aluno B permanece system após tentativa de A';
  else raise notice 'FALHA Preferência do aluno B alterada para % por A', v; end if;
end $$;

-- Sem autenticação (auth.uid() nulo)
select teste('Visitante sem sessão não altera preferência de A',
  null,
  $c$update public.profiles set theme_preference = 'light' where id = 'a0000000-0000-0000-0000-000000000001'$c$,
  null, 0);

select teste('Visitante sem sessão não lê preferências',
  null,
  $c$select theme_preference from public.profiles$c$,
  null, 0);

-- Administrador: leitura pela política existente, escrita somente do próprio perfil
select teste('Administrador lê preferência de aluno A (política perfil_leitura existente)',
  'a0000000-0000-0000-0000-000000000004',
  $c$select theme_preference from public.profiles where id = 'a0000000-0000-0000-0000-000000000001'$c$,
  null, 1);

select teste('Administrador não altera preferência de aluno A',
  'a0000000-0000-0000-0000-000000000004',
  $c$update public.profiles set theme_preference = 'light' where id = 'a0000000-0000-0000-0000-000000000001'$c$,
  null, 0);

do $$
declare v text;
begin
  select theme_preference into v from public.profiles where id = 'a0000000-0000-0000-0000-000000000001';
  if v = 'dark' then raise notice 'PASS Preferência de A permanece dark após tentativa do administrador';
  else raise notice 'FALHA Preferência de A alterada para % pelo administrador', v; end if;
end $$;

-- Sem política de inserção em profiles: o perfil só é criado pelo gatilho de auth.users.
select teste('Aluno A não cria perfil para outro usuário (sem política de INSERT)',
  'a0000000-0000-0000-0000-000000000001',
  $c$insert into public.profiles (id, nome_exibicao) values ('a0000000-0000-0000-0000-000000000009', 'Intruso')$c$,
  'row-level security');

-- Sem política de DELETE em profiles: exclusão afeta zero linhas.
select teste('Aluno A não exclui o perfil do aluno B (sem política de DELETE)',
  'a0000000-0000-0000-0000-000000000001',
  $c$delete from public.profiles where id = 'a0000000-0000-0000-0000-000000000006'$c$,
  null, 0);
