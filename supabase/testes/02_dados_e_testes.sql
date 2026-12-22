
-- Usuários (o gatilho cria perfil e papel de aluno)
insert into auth.users (id, email, raw_user_meta_data) values
 ('a0000000-0000-0000-0000-000000000001', 'aluno.a@teste', '{"nome":"Aluno A"}'),
 ('a0000000-0000-0000-0000-000000000002', 'autor@teste', '{"nome":"Autora"}'),
 ('a0000000-0000-0000-0000-000000000003', 'revisor@teste', '{"nome":"Revisor"}'),
 ('a0000000-0000-0000-0000-000000000004', 'admin@teste', '{"nome":"Admin"}'),
 ('a0000000-0000-0000-0000-000000000005', 'instrutor@teste', '{"nome":"Instrutor"}'),
 ('a0000000-0000-0000-0000-000000000006', 'aluno.b@teste', '{"nome":"Aluno B"}');

insert into public.user_roles (user_id, papel) values
 ('a0000000-0000-0000-0000-000000000002', 'autor'), ('a0000000-0000-0000-0000-000000000003', 'revisor_pedagogico'), ('a0000000-0000-0000-0000-000000000004', 'administrador'), ('a0000000-0000-0000-0000-000000000005', 'instrutor');

-- Estrutura (feita pelo servidor, sem chamador de usuário)
insert into public.trilhas (id, slug, titulo, publicada) values
 ('b0000000-0000-0000-0000-000000000001', 'html', 'HTML', true);
insert into public.modulos (id, trilha_id, titulo, ordem) values
 ('c0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000001', 'Básico', 1);
insert into public.nos_roadmap (id, trilha_id, titulo, objetivo) values
 ('d0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000001', 'Estrutura', 'Estrutura de documentos'),
 ('d0000000-0000-0000-0000-000000000002', 'b0000000-0000-0000-0000-000000000001', 'Semântica', 'Tags semânticas');

-- Aula criada pela autora (rascunho, versão 1)
insert into public.aulas (id, modulo_id, no_id, slug, titulo, objetivos, conteudo_markdown, autor_id) values
 ('e0000000-0000-0000-0000-000000000001', 'c0000000-0000-0000-0000-000000000001',
  'd0000000-0000-0000-0000-000000000001', 'estrutura-html', 'Estrutura do HTML',
  '{"Identificar elementos"}', 'Texto inicial da aula.', 'a0000000-0000-0000-0000-000000000002');

insert into public.exercicios (id, aula_id, tipo, enunciado) values
 ('f0000000-0000-0000-0000-000000000001', 'e0000000-0000-0000-0000-000000000001', 'objetiva', 'Qual tag define o documento?');
insert into public.gabaritos_exercicio (exercicio_id, conteudo) values
 ('f0000000-0000-0000-0000-000000000001', '{"resposta":"html"}');

-- Competências
insert into public.competencias (id, slug, nome, descricao, dimensao) values
 ('91000000-0000-0000-0000-000000000001', 'web-estrutura', 'Estrutura web', 'Estrutura de páginas', 'desenvolvimento_web'),
 ('91000000-0000-0000-0000-000000000002', 'web-avancada', 'Web avançada', 'Depende da estrutura', 'desenvolvimento_web');
insert into public.competencias_pre_requisito values
 ('91000000-0000-0000-0000-000000000002', '91000000-0000-0000-0000-000000000001');

-- ====================== TESTES ======================
select public.teste('Aluno não lê gabarito', 'a0000000-0000-0000-0000-000000000001',
  'select 1 from public.gabaritos_exercicio', null, 0);
select public.teste('Aluno lê exercício de aula publicada? (aula ainda é rascunho: 0 linhas)', 'a0000000-0000-0000-0000-000000000001',
  'select 1 from public.exercicios', null, 0);
select public.teste('Autora altera conteúdo (gera versão 2)', 'a0000000-0000-0000-0000-000000000002',
  $q$update public.aulas set conteudo_markdown = 'Texto revisado.' where id = 'e0000000-0000-0000-0000-000000000001'$q$);
select public.teste('Versão 2 foi gravada como snapshot', 'a0000000-0000-0000-0000-000000000002',
  $q$select 1 from public.versoes_aula where aula_id = 'e0000000-0000-0000-0000-000000000001' and numero = 2 having count(*) = 1$q$, null, 1);
select public.teste('Autora envia para revisão', 'a0000000-0000-0000-0000-000000000002',
  $q$update public.aulas set estado = 'em_revisao' where id = 'e0000000-0000-0000-0000-000000000001'$q$);
select public.teste('Autora tenta aprovar a própria aula (deve falhar)', 'a0000000-0000-0000-0000-000000000002',
  $q$update public.aulas set estado = 'aprovado' where id = 'e0000000-0000-0000-0000-000000000001'$q$,
  'Somente revisor');
select public.teste('Administrador tenta aprovar sem parecer (deve falhar)', 'a0000000-0000-0000-0000-000000000004',
  $q$update public.aulas set estado = 'aprovado' where id = 'e0000000-0000-0000-0000-000000000001'$q$,
  'Somente revisor');
select public.teste('Revisor tenta registrar parecer em nome do administrador (deve falhar)', 'a0000000-0000-0000-0000-000000000003',
  $q$insert into public.revisoes_pedagogicas (aula_id, numero_versao, revisor_id, decisao, parecer)
     values ('e0000000-0000-0000-0000-000000000001', 2, 'a0000000-0000-0000-0000-000000000004', 'aprovada', 'Parecer de teste com dez letras')$q$,
  'Parecer deve ser registrado');
select public.teste('Autora tenta registrar parecer da própria aula (deve falhar)', 'a0000000-0000-0000-0000-000000000002',
  $q$insert into public.revisoes_pedagogicas (aula_id, numero_versao, revisor_id, decisao, parecer)
     values ('e0000000-0000-0000-0000-000000000001', 2, 'a0000000-0000-0000-0000-000000000002', 'aprovada', 'Autoaprovação não permitida')$q$,
  'Autor não pode revisar');
select public.teste('Revisor registra parecer favorável na versão 2', 'a0000000-0000-0000-0000-000000000003',
  $q$insert into public.revisoes_pedagogicas (aula_id, numero_versao, revisor_id, decisao, parecer)
     values ('e0000000-0000-0000-0000-000000000001', 2, 'a0000000-0000-0000-0000-000000000003', 'aprovada', 'Conteúdo correto e sequência adequada')$q$);
select public.teste('Revisor aprova a aula', 'a0000000-0000-0000-0000-000000000003',
  $q$update public.aulas set estado = 'aprovado' where id = 'e0000000-0000-0000-0000-000000000001'$q$);
select public.teste('Autora tenta publicar aula aprovada (deve falhar)', 'a0000000-0000-0000-0000-000000000002',
  $q$update public.aulas set estado = 'publicado' where id = 'e0000000-0000-0000-0000-000000000001'$q$,
  'Somente administrador');
select public.teste('Administrador publica aula aprovada', 'a0000000-0000-0000-0000-000000000004',
  $q$update public.aulas set estado = 'publicado' where id = 'e0000000-0000-0000-0000-000000000001'$q$);
select public.teste('Aluno agora lê a aula publicada', 'a0000000-0000-0000-0000-000000000001',
  'select 1 from public.aulas', null, 1);
select public.teste('Aluno lê exercício da aula publicada (sem gabarito)', 'a0000000-0000-0000-0000-000000000001',
  'select 1 from public.exercicios', null, 1);
select public.teste('Autora edita conteúdo publicado: volta a revisao_necessaria e gera versão 3', 'a0000000-0000-0000-0000-000000000002',
  $q$update public.aulas set conteudo_markdown = 'Ajuste após publicação.' where id = 'e0000000-0000-0000-0000-000000000001'$q$);
select public.teste('Estado após edição é revisao_necessaria', 'a0000000-0000-0000-0000-000000000002',
  $q$select 1 from public.aulas where id = 'e0000000-0000-0000-0000-000000000001' and estado = 'revisao_necessaria' and versao_atual = 3$q$, null, 1);
select public.teste('Revisor tenta alterar conteúdo que revisa (deve falhar)', 'a0000000-0000-0000-0000-000000000003',
  $q$update public.aulas set conteudo_markdown = 'Alteração indevida' where id = 'e0000000-0000-0000-0000-000000000001'$q$,
  null, 0);
select public.teste('Administrador tenta publicar aula em revisão necessária sem aprovação (deve falhar)', 'a0000000-0000-0000-0000-000000000004',
  $q$update public.aulas set estado = 'publicado' where id = 'e0000000-0000-0000-0000-000000000001'$q$,
  'Transição editorial não permitida');

select public.teste('Autora lê gabarito das próprias aulas', 'a0000000-0000-0000-0000-000000000002',
  'select 1 from public.gabaritos_exercicio', null, 1);
select public.teste('Revisor lê gabarito para avaliar a aula', 'a0000000-0000-0000-0000-000000000003',
  'select 1 from public.gabaritos_exercicio', null, 1);

-- Avaliações (Decisão 01): toda avaliação precisa de evidência (entrega ou tentativa)
insert into public.projetos (id, user_id, titulo) values
 ('ab000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'Página de estrutura');
insert into public.entregas_projeto (id, projeto_id, user_id, resumo) values
 ('ac000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'Página HTML com estrutura semântica');
select public.teste('Aluno não registra avaliação para si', 'a0000000-0000-0000-0000-000000000001',
  $q$insert into public.avaliacoes (user_id, avaliador_id, competencia_id, estado, nivel_proposto, evidencias, justificativa, entrega_id)
     values ('a0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', '91000000-0000-0000-0000-000000000001', 'aprovado', 'introducao', '[]', 'Tentativa de autoavaliação', 'ac000000-0000-0000-0000-000000000001')$q$,
  'instrutor autorizado');
select public.teste('Avançada não pode ser aprovada sem pré-requisito', 'a0000000-0000-0000-0000-000000000005',
  $q$insert into public.avaliacoes (user_id, avaliador_id, competencia_id, estado, nivel_proposto, evidencias, justificativa, entrega_id)
     values ('a0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000005', '91000000-0000-0000-0000-000000000002', 'aprovado', 'introducao', '[]', 'Avaliação de teste sem pré-requisito', 'ac000000-0000-0000-0000-000000000001')$q$,
  'Pré-requisitos');
select public.teste('Instrutor não avalia a si mesmo', 'a0000000-0000-0000-0000-000000000005',
  $q$insert into public.avaliacoes (user_id, avaliador_id, competencia_id, estado, nivel_proposto, evidencias, justificativa, entrega_id)
     values ('a0000000-0000-0000-0000-000000000005', 'a0000000-0000-0000-0000-000000000005', '91000000-0000-0000-0000-000000000001', 'aprovado', 'introducao', '[]', 'Avaliação de si mesmo', 'ac000000-0000-0000-0000-000000000001')$q$,
  'row-level security');
select public.teste('Instrutor aprova competência de estrutura web', 'a0000000-0000-0000-0000-000000000005',
  $q$insert into public.avaliacoes (user_id, avaliador_id, competencia_id, estado, nivel_proposto, evidencias, justificativa, entrega_id)
     values ('a0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000005', '91000000-0000-0000-0000-000000000001', 'aprovado', 'compreensao', '["projeto-1"]', 'Projeto atende aos critérios', 'ac000000-0000-0000-0000-000000000001')$q$);
select public.teste('Aprovação atualiza o estado atual da competência do aluno', 'a0000000-0000-0000-0000-000000000001',
  $q$select 1 from public.competencias_usuario where user_id = 'a0000000-0000-0000-0000-000000000001' and estado = 'aprovado' and nivel_atual = 'compreensao'$q$, null, 1);
select public.teste('Aluno não grava competência diretamente', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.competencias_usuario set estado = 'aprovado', nivel_atual = 'autonomia'$q$, null, 0);
select public.teste('Agora a avançada pode ser aprovada (pré-requisito cumprido)', 'a0000000-0000-0000-0000-000000000005',
  $q$insert into public.avaliacoes (user_id, avaliador_id, competencia_id, estado, nivel_proposto, evidencias, justificativa, entrega_id)
     values ('a0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000005', '91000000-0000-0000-0000-000000000002', 'aprovado', 'introducao', '[]', 'Pré-requisito já aprovado', 'ac000000-0000-0000-0000-000000000001')$q$);
select public.teste('Avaliação não pode ser alterada', 'a0000000-0000-0000-0000-000000000005',
  $q$update public.avaliacoes set estado = 'necessita_revisao'$q$, null, 0);

-- Progresso, tentativas, IA e isolamento entre alunos
select public.teste('Aluno não altera o próprio progresso diretamente', 'a0000000-0000-0000-0000-000000000001',
  $q$update public.progresso_aprendizagem set estado = 'concluido'$q$, null, 0);
select public.teste('Aluno não registra tentativa em nome de outro', 'a0000000-0000-0000-0000-000000000001',
  $q$insert into public.tentativas_exercicio (exercicio_id, user_id, resposta, resultado)
     values ('f0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000006', '{"r":"html"}', 'correta')$q$,
  'row-level security');
select public.teste('Aluno não consome registro de IA alheio', 'a0000000-0000-0000-0000-000000000001',
  $q$insert into public.consumo_ia (user_id, provedor, modelo, status) values ('a0000000-0000-0000-0000-000000000006', 'openai', 'modelo', 'sucesso')$q$,
  'row-level security');
select public.teste('Aluno B não vê avaliações do aluno A', 'a0000000-0000-0000-0000-000000000006',
  'select 1 from public.avaliacoes', null, 0);
select public.teste('Aluno A vê as próprias avaliações', 'a0000000-0000-0000-0000-000000000001',
  'select 1 from public.avaliacoes', null, 2);
select public.teste('Aluno A não vê competências de outro aluno', 'a0000000-0000-0000-0000-000000000006',
  'select 1 from public.competencias_usuario', null, 0);

-- Imutabilidade: testada como superusuário, que ignora RLS mas não ignora gatilhos.
-- Simula o servidor com chave de serviço.
do $$
declare falhou boolean;
begin
  begin update public.eventos_editoriais set para_estado = 'publicado'; falhou := false;
  exception when others then falhou := sqlerrm ilike '%imutável%'; end;
  raise notice '% Eventos editoriais imutáveis (superusuário)', case when falhou then 'PASS' else 'FALHA' end;

  begin delete from public.versoes_aula; falhou := false;
  exception when others then falhou := sqlerrm ilike '%imutável%'; end;
  raise notice '% Versões de aula não podem ser apagadas (superusuário)', case when falhou then 'PASS' else 'FALHA' end;

  begin update public.avaliacoes set estado = 'necessita_revisao'; falhou := false;
  exception when others then falhou := sqlerrm ilike '%imutável%'; end;
  raise notice '% Avaliações imutáveis (superusuário)', case when falhou then 'PASS' else 'FALHA' end;
end $$;
