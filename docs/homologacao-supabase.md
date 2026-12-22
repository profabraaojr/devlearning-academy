# Procedimento de homologação no Supabase

Status: procedimento preparado. Não executado. Depende de projeto Supabase de desenvolvimento criado pelo responsável pela plataforma.

Regra: nenhuma execução em produção sem autorização explícita e registrada. Os valores de chave nunca são colocados no chat, em arquivos versionados ou em documentos.

## 1. Pré-requisitos

- Projeto Supabase de desenvolvimento criado (ver `lacunas-e-riscos.md`, seção 4).
- CLI do Supabase instalada na máquina do responsável.
- Variáveis do ambiente de desenvolvimento preenchidas em `.env.local`, usando `.env.example` como modelo.

## 2. Configurar o projeto de desenvolvimento

1. Confirmar que o projeto é o de desenvolvimento, pelo nome e pela região no painel. Não usar o projeto de produção.
2. Vincular a pasta do repositório ao projeto:

```bash
supabase link --project-ref <ref-do-projeto-de-desenvolvimento>
```

3. Confirmar que a autenticação por e-mail e senha está habilitada, e que a confirmação de e-mail está configurada conforme a política do projeto.

## 3. Aplicar as migrações

Ordem obrigatória: `0001_schema_inicial.sql`, depois `0002_entrega_competencias.sql`.

```bash
supabase db push
```

Verificação após aplicar, com o SQL Editor do painel ou com `psql` usando a string de conexão do projeto de desenvolvimento. O script abaixo só lê metadados:

```bash
psql "<string-de-conexao-dev>" -f supabase/testes/verificar_estado.sql
```

Resultado esperado: as duas migrações com todos os objetos encontrados, 32 tabelas em `public`, RLS ativo em todas, 54 políticas e 25 gatilhos (valores da validação local; podem diferir se o Supabase criar objetos próprios).

## 4. Criar usuários de teste

Criar cinco usuários fictícios no painel de Autenticação, com e-mails de domínio de teste (por exemplo, `aluno.teste@exemplo.invalid`). Senhas são escolhidas pelo responsável e guardadas no gerenciador de senhas, nunca no chat.

| Papel | Uso |
|---|---|
| aluno A | Cria e envia entregas próprias |
| aluno B | Verifica isolamento entre alunos |
| instrutor | Avalia entregas de outros |
| administrador | Verifica permissões administrativas |
| autor | Verifica que não tem papel de avaliação |

Papéis são atribuídos em `user_roles` pela chave de serviço, por um comando executado pelo responsável. O primeiro administrador é inserido manualmente (ver `README.md`).

## 5. Testes a executar no projeto de desenvolvimento

Executar com a chave anônima para os usuários de teste. Chave de serviço só para preparação de dados.

| Verificação | Resultado esperado |
|---|---|
| Aluno A cria entrega para si | Permitido, estado `pending` |
| Aluno A cria entrega com `user_id` de outro usuário | Bloqueado |
| Aluno B lê entrega do aluno A | Bloqueado (sem linhas) |
| Aluno A altera `reviewer_id`, `feedback` ou `reviewed_at` | Bloqueado |
| Aluno A aprova a própria entrega | Bloqueado |
| Instrutor assume entrega (`pending` para `under_review`) | Permitido, grava `reviewer_id` |
| Instrutor avalia sem parecer de pelo menos 10 caracteres | Bloqueado |
| Instrutor avalia entrega que criou para si | Bloqueado |
| Instrutor aprova ou devolve com parecer | Permitido, grava `reviewed_at` |
| Administrador altera entrega aprovada | Bloqueado |
| Autor sem papel de avaliação lê entrega para avaliar | Bloqueado |
| Qualquer usuário exclui entrega | Bloqueado (gatilho e RLS) |

## 6. Verificar a trilha de auditoria

1. Após o ciclo completo (envio, assunção, devolução, reenvio, aprovação), consultar `auditoria_entregas` com a chave de serviço.
2. Esperado: um registro por evento, com estado anterior e novo, e ator.
3. Aluno dono da entrega lê os próprios eventos. Aluno sem relação não lê. Instrutor lê.
4. Tentar `UPDATE` e `DELETE` em `auditoria_entregas` com a chave de serviço: deve ser bloqueado pelo gatilho.

## 7. Registro dos resultados

Para cada verificação, registrar em `docs/homologacao-supabase-resultados.md` (a criar na execução): data, projeto (apenas o nome, nunca a chave), usuário de teste usado, resultado observado e captura de tela ou saída do console, quando houver.

## 8. Critérios para declarar homologado

- Todas as linhas da tabela da seção 5 com resultado igual ao esperado.
- Auditoria da seção 6 verificada.
- Migrações aplicadas sem erro, com `verificar_estado.sql` executado e registrado.

Enquanto isso não ocorrer, o estado é "testado localmente", não "homologado no Supabase".

## 9. Produção

Só após homologação em desenvolvimento e autorização explícita do responsável pela plataforma, registrada por escrito. A aplicação em produção usa o mesmo `supabase db push`, em projeto separado, com a mesma ordem de migrações.
