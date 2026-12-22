-- Testes da migração 0002: entrega_competencias e auditoria_entregas.
-- Executado após 02_dados_e_testes.sql (reaproveita os usuários e a competência 91000000-...-0001).
--   A = aluno A | B = aluno B | W = autora (papel autor) | I = instrutor | ADM = administrador
--   E1 = entrega de A aprovada pelo instrutor I
--   E2 = entrega de A devolvida para revisão e reenviada
--   E3 = entrega criada pelo próprio instrutor I (teste de autoavaliação)

-- ---------- Criação ----------
select public.teste('Aluno A cria a própria entrega E1 (pending)', 'a0000000-0000-0000-0000-000000000001',
  $q$insert into public.entrega_competencias (id, user_id, competency_id, evidence)
     values ('e2000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001',
             '91000000-0000-0000-0000-000000000001', '[{"tipo":"link","url":"https://exemplo.invalid/pagina"}]')$q$);

select public.teste('Aluno A não cria entrega em nome de B', 'a0000000-0000-0000-0000-000000000001',
  $q$insert into public.entrega_competencias (user_id, competency_id, evidence)
     values ('a0000000-0000-0000-0000-000000000006', '91000000-0000-0000-0000-000000000001', '[{"tipo":"texto"}]')$q$,
  'Somente o próprio estudante');

select public.teste('Nova entrega não pode nascer aprovada', 'a0000000-0000-0000-0000-000000000001',
  $q$insert into public.entrega_competencias (user_id, competency_id, evidence, status)
     values ('a0000000-0000-0000-0000-000000000001', '91000000-0000-0000-0000-000000000001', '[{"tipo":"texto"}]', 'approved')$q$,
  'deve iniciar pendente');

select public.teste('Entrega sem evidência é recusada', 'a0000000-0000-0000-0000-000000000001',
  $q$insert into public.entrega_competencias (user_id, competency_id, evidence)
     values ('a0000000-0000-0000-0000-000000000001', '91000000-0000-0000-0000-000000000001', '[]')$q$,
  'ao menos uma evidência');

select public.teste('Estados permitidos estão restritos no catálogo de restrições', 'a0000000-0000-0000-0000-000000000001',
  $q$select 1 from pg_constraint
     where conrelid = 'public.entrega_competencias'::regclass and contype = 'c'
       and pg_get_constraintdef(oid) ilike '%under_review%' and pg_get_constraintdef(oid) ilike '%needs_revision%'
       and pg_get_constraintdef(oid) ilike '%approved%' and pg_get_constraintdef(oid) ilike '%pending%'$q$, null, 1);

-- ---------- Leitura ----------
select public.teste('Aluno A lê a própria entrega', 'a0000000-0000-0000-0000-000000000001',
  $q$select 1 from public.entrega_competencias where id = 'e2000000-0000-0000-0000-000000000001'$q$, null, 1);

select public.teste('Aluno B não lê a entrega de A', 'a0000000-0000-0000-0000-000000000006',
  $q$select 1 from public.entrega_competencias where id = 'e2000000-0000-0000-0000-000000000001'$q$, null, 0);

-- ---------- Estudante ----------
select public.teste('Aluno A atualiza evidências enquanto pending', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.entrega_competencias
     set evidence = '[{"tipo":"link","url":"https://exemplo.invalid/pagina"},{"tipo":"texto","conteudo":"Justificativa."}]'
     where id = 'e2000000-0000-0000-0000-000000000001'$q$, null, 1);

select public.teste('Aluno A não altera o avaliador', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.entrega_competencias set reviewer_id = 'a0000000-0000-0000-0000-000000000005'
     where id = 'e2000000-0000-0000-0000-000000000001'$q$,
  'não pode alterar avaliador');

select public.teste('Aluno A não aprova a própria entrega', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.entrega_competencias set status = 'approved', feedback = 'Autoaprovação de teste'
     where id = 'e2000000-0000-0000-0000-000000000001'$q$,
  'não pode alterar');

select public.teste('Aluno A não assume a própria entrega como avaliador', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.entrega_competencias set status = 'under_review', reviewer_id = 'a0000000-0000-0000-0000-000000000001'
     where id = 'e2000000-0000-0000-0000-000000000001'$q$,
  'não pode alterar');

-- ---------- Avaliação ----------
select public.teste('Instrutor I assume E1 (pending -> under_review)', 'a0000000-0000-0000-0000-000000000005',
  $q$update public.entrega_competencias set status = 'under_review', reviewer_id = 'a0000000-0000-0000-0000-000000000005'
     where id = 'e2000000-0000-0000-0000-000000000001'$q$, null, 1);

select public.teste('Aluno A altera evidência durante a análise (permitido: não há conclusão)', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.entrega_competencias
     set evidence = '[{"tipo":"link","url":"https://exemplo.invalid/pagina"},{"tipo":"texto","conteudo":"Complemento."}]'
     where id = 'e2000000-0000-0000-0000-000000000001'$q$, null, 1);

select public.teste('Conclusão sem parecer é recusada', 'a0000000-0000-0000-0000-000000000005',
  $q$update public.entrega_competencias set status = 'approved' where id = 'e2000000-0000-0000-0000-000000000001'$q$,
  'Parecer pedagógico é obrigatório');

select public.teste('Instrutor I aprova E1 com parecer', 'a0000000-0000-0000-0000-000000000005',
  $q$update public.entrega_competencias set status = 'approved', feedback = 'Critérios atendidos e evidência verificada.'
     where id = 'e2000000-0000-0000-0000-000000000001'$q$, null, 1);

select public.teste('Data de avaliação foi definida pelo banco', 'a0000000-0000-0000-0000-000000000001',
  $q$select 1 from public.entrega_competencias
     where id = 'e2000000-0000-0000-0000-000000000001' and reviewed_at is not null and reviewer_id is not null$q$, null, 1);

select public.teste('Aluno A não altera entrega aprovada', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.entrega_competencias set evidence = '[]' where id = 'e2000000-0000-0000-0000-000000000001'$q$,
  'Entrega aprovada é final');

select public.teste('Administrador não altera entrega aprovada', 'a0000000-0000-0000-0000-000000000004',
  $q$update public.entrega_competencias set feedback = 'Alteração pelo administrador ....' where id = 'e2000000-0000-0000-0000-000000000001'$q$,
  'Entrega aprovada é final');

-- ---------- Segunda entrega: devolução e reenvio ----------
select public.teste('Aluno A cria E2 (pending)', 'a0000000-0000-0000-0000-000000000001',
  $q$insert into public.entrega_competencias (id, user_id, competency_id, evidence)
     values ('e2000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001',
             '91000000-0000-0000-0000-000000000001', '[{"tipo":"texto","conteudo":"Primeira versão."}]')$q$);

select public.teste('Não é possível atribuir E2 a outra pessoa ao assumir', 'a0000000-0000-0000-0000-000000000005',
  $q$update public.entrega_competencias set status = 'under_review', reviewer_id = 'a0000000-0000-0000-0000-000000000006'
     where id = 'e2000000-0000-0000-0000-000000000002'$q$,
  'deve ser quem executa');

select public.teste('Autora (sem papel de avaliação) não enxerga E2 para avaliar', 'a0000000-0000-0000-0000-000000000002',
  $q$update public.entrega_competencias set status = 'under_review', reviewer_id = 'a0000000-0000-0000-0000-000000000002'
     where id = 'e2000000-0000-0000-0000-000000000002'$q$, null, 0);

select public.teste('Transição pending -> approved sem análise é recusada', 'a0000000-0000-0000-0000-000000000005',
  $q$update public.entrega_competencias set status = 'approved', feedback = 'Aprovação direta sem análise.'
     where id = 'e2000000-0000-0000-0000-000000000002'$q$,
  'não permitida');

select public.teste('Instrutor I assume E2', 'a0000000-0000-0000-0000-000000000005',
  $q$update public.entrega_competencias set status = 'under_review', reviewer_id = 'a0000000-0000-0000-0000-000000000005'
     where id = 'e2000000-0000-0000-0000-000000000002'$q$, null, 1);

select public.teste('Instrutor I devolve E2 com parecer', 'a0000000-0000-0000-0000-000000000005',
  $q$update public.entrega_competencias set status = 'needs_revision', feedback = 'Falta explicar a escolha da estrutura.'
     where id = 'e2000000-0000-0000-0000-000000000002'$q$, null, 1);

select public.teste('Aluno A reenvia E2 com evidência (needs_revision -> pending)', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.entrega_competencias
     set status = 'pending', evidence = '[{"tipo":"texto","conteudo":"Segunda versão com explicação."}]'
     where id = 'e2000000-0000-0000-0000-000000000002'$q$, null, 1);

select public.teste('Aluno A não altera o parecer da devolução', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.entrega_competencias set feedback = 'Parecer alterado pelo aluno.'
     where id = 'e2000000-0000-0000-0000-000000000002'$q$,
  'não pode alterar');

-- ---------- Autoavaliação de instrutor ----------
select public.teste('Instrutor cria entrega para si (E3)', 'a0000000-0000-0000-0000-000000000005',
  $q$insert into public.entrega_competencias (id, user_id, competency_id, evidence)
     values ('e2000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000005',
             '91000000-0000-0000-0000-000000000001', '[{"tipo":"texto","conteudo":"Entrega de teste."}]')$q$);

select public.teste('Instrutor não avalia a própria entrega', 'a0000000-0000-0000-0000-000000000005',
  $q$update public.entrega_competencias set status = 'under_review', reviewer_id = 'a0000000-0000-0000-0000-000000000005'
     where id = 'e2000000-0000-0000-0000-000000000003'$q$,
  'não pode alterar');

-- ---------- Exclusão ----------
select public.teste('Aluno A não exclui entrega', 'a0000000-0000-0000-0000-000000000001',
  $q$delete from public.entrega_competencias where id = 'e2000000-0000-0000-0000-000000000001'$q$, null, 0);

select public.teste('Administrador não exclui entrega', 'a0000000-0000-0000-0000-000000000004',
  $q$delete from public.entrega_competencias where id = 'e2000000-0000-0000-0000-000000000001'$q$, null, 0);

-- ---------- Auditoria ----------
-- E1: criada, evidência, assunção, evidência na análise, conclusão = 5 eventos
select public.teste('Auditoria de E1 registra os 5 eventos esperados', 'a0000000-0000-0000-0000-000000000001',
  $q$select 1 from public.auditoria_entregas where entrega_id = 'e2000000-0000-0000-0000-000000000001' having count(*) = 5$q$, null, 1);

select public.teste('Aluno B não lê a auditoria de E1', 'a0000000-0000-0000-0000-000000000006',
  $q$select 1 from public.auditoria_entregas where entrega_id = 'e2000000-0000-0000-0000-000000000001'$q$, null, 0);

select public.teste('Instrutor lê a auditoria de E1', 'a0000000-0000-0000-0000-000000000005',
  $q$select 1 from public.auditoria_entregas where entrega_id = 'e2000000-0000-0000-0000-000000000001' having count(*) = 5$q$, null, 1);

select public.teste('Auditoria não pode ser alterada pelo estudante', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.auditoria_entregas set evento = 'criada'$q$, null, 0);

-- Imutabilidade verificada como superusuário (ignora RLS, o gatilho continua ativo)
do $$
begin
  begin
    update public.auditoria_entregas set evento = 'criada';
    raise notice 'FALHA auditoria foi alterada';
  exception when others then
    if sqlerrm ilike '%imutável%' then raise notice 'PASS (erro esperado) auditoria é imutável como superusuário';
    else raise notice 'FALHA auditoria: %', sqlerrm; end if;
  end;
  begin
    delete from public.entrega_competencias where id = 'e2000000-0000-0000-0000-000000000001';
    raise notice 'FALHA entrega foi excluída';
  exception when others then
    if sqlerrm ilike '%não podem ser excluídas%' then raise notice 'PASS (erro esperado) gatilho impede exclusão como superusuário';
    else raise notice 'FALHA exclusão: %', sqlerrm; end if;
  end;
end $$;

-- ---------- Índices ----------
select public.teste('Índices de estudante, competência, projeto e situação existem', 'a0000000-0000-0000-0000-000000000001',
  $q$select 1 from pg_indexes where tablename = 'entrega_competencias'
     and indexname in ('entrega_competencias_user_id_idx','entrega_competencias_competency_id_idx',
                       'entrega_competencias_project_id_idx','entrega_competencias_status_idx')
     having count(*) = 4$q$, null, 1);
