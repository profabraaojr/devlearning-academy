# Lacunas, riscos e dependências externas

Atualizado após a Atualização Oficial das Decisões. As cinco questões abertas na versão anterior foram decididas. Este documento registra como cada decisão foi tratada, o que ainda está em aberto, e o que depende de ações externas.

## 1. Questões anteriormente abertas: situação

| # | Questão | Decisão oficial | Tratamento no projeto | Situação |
| --- | --- | --- | --- | --- |
| 1 | Validação da aprendizagem | Decisão 01 | Testes no navegador são formativos. Projetos e competências práticas exigem avaliação de instrutor autorizado. Estados e registro de avaliações implementados no esquema. | Resolvida no esquema. Falta a interface de avaliação (Etapa 2). |
| 2 | Fonte de verdade do conteúdo | Decisão 02 (governança) | Banco é a fonte de verdade do estado editorial, com histórico imutável. Arquivos em `content/` servem como formato de importação e exportação. Ver ADR-007 revisado. | Resolvida no modelo. Falta o importador (Etapa 1). |
| 3 | Competências | Decisão 03 | Oito dimensões, quatro níveis, campos obrigatórios, pré-requisitos e separação entre acesso, atividade e demonstração. | Estrutura resolvida. Os conteúdos das competências precisam ser redigidos por professor. |
| 4 | Papel de instrutor | Decisão 01 e 02 | Instrutor autorizado é o papel `instrutor`, atribuído por administrador. Autor e revisor pedagógico são papéis separados. | Resolvida. Escopo por trilha não foi definido e fica fora desta versão. |
| 5 | Entrega em uma ou duas etapas | Decisão 05 | Duas etapas. Etapa 1 é o MVP estrutural. Etapa 2 é o MVP pedagógico completo. | Resolvida. |

## 2. Itens que o esquema já garante

Estas garantias estão no banco e foram verificadas pela suíte de testes em `supabase/testes/`, executada inteira em PostgreSQL 16 local (91 testes aprovados, 0 falhas, em 2026-12-21). Verificação local, não no Supabase (ver seção 6):

- Aula nasce como rascunho, com versão 1 e histórico inicial.
- Toda alteração de conteúdo gera nova versão. Se a aula estava publicada, volta para revisão necessária. Se estava aprovada, volta para rascunho.
- Aprovação exige parecer favorável de revisor pedagógico diferente do autor, sobre a versão atual.
- Administrador não publica sem aprovação, e não aprova sem revisor. A regra vale para qualquer chamador, inclusive a chave de serviço, porque está em gatilho e não em política de acesso.
- Histórico editorial, versões, pareceres, avaliações e consumo de IA não podem ser alterados nem apagados, nem por administrador.
- Avaliação exige evidência (entrega ou tentativa) e não pode ser feita pelo próprio aluno nem pelo próprio instrutor.
- Competência avançada não pode ser aprovada antes dos pré-requisitos.
- Estado atual da competência só muda por avaliação registrada. Aluno não consegue gravá-lo.
- Gabarito e progresso não são legíveis ou graváveis pelo aluno diretamente.

## 3. Pendências do esquema

Estas itens não estão resolvidos no banco. São decisões de implementação ou lacunas conhecidas.

**3.1 Entrega por competência (`entrega_competencias`). Implementada e testada localmente.** A tabela existe na migração `0002_entrega_competencias.sql`, com RLS, gatilho de validação, auditoria e bloqueio de exclusão. Os 91 testes da suíte local passam. Ainda não foi homologada no Supabase. Ponto em aberto: o estado `aguardando_avaliacao` de `competencias_usuario` ainda não é gravado automaticamente por entrega; o vínculo entre a entrega e a competência existe, mas o gatilho que propaga esse estado para `competencias_usuario` não foi criado nesta versão. Precisa de decisão antes da Etapa 2.

**3.2 Correção automática de questões objetivas.** O gabarito está protegido, mas a função de correção no servidor ainda não existe. Ela deve receber a resposta, consultar o gabarito com a chave de serviço e gravar a tentativa com `verificada_no_servidor = true`. Entra na Etapa 1.

**3.3 Escopo de instrutor.** O papel é global. Um instrutor avalia qualquer aluno. Se a plataforma tiver turmas, será preciso restringir por trilha ou turma.

**3.4 Retenção de dados.** A política de retenção de mensagens do tutor (90 dias) é uma proposta. Precisa de tarefa agendada e de aprovação do responsável pela plataforma.

**3.5 Primeiro administrador.** Não há forma de criá-lo pela aplicação. Inserção manual com chave de serviço, em cada ambiente.

**3.6 Gatilhos de `atualizado_em`.** Só `aulas` tem atualização automática. As demais tabelas devem ser tratadas na camada de serviços.

**3.2 Leitura da preferência de tema por administradores. Decidido: manter a política existente.** A política `perfil_leitura` permite que administradores leiam todos os perfis, e portanto a preferência de qualquer usuário. Ela foi mantida sem alteração, e o comportamento está documentado em `docs/homologacao-preferencia-tema.md`. Administradores não alteram a preferência de outros usuários. Se a preferência precisar ficar visível só para o próprio usuário, será preciso uma política nova, o que altera a RLS existente e exige aprovação. Essa decisão ainda não foi validada no Supabase real (item 9 da lista de verificação).

**3.3 Persistência do tema no perfil. Implementada, sem validação externa.** Código em `src/ui/tema/sincronizacao.ts`, repositório em `src/infra/supabase/preferencia-tema.ts` e migração `0003_preferencia_tema.sql`. Testada com 14 testes unitários de repositório falso (não são de integração) e 16 resultados SQL locais, dos quais 11 de RLS e permissão, com stub de `auth.uid()`. Não aplicada em produção e não validada contra Supabase real. O login ainda não tem interface, então o fluxo autenticado no navegador não foi exercitado. Lista de verificação em `docs/homologacao-preferencia-tema.md`.

## 4. Dependências externas e credenciais

Esta lista traz apenas nomes. Nenhum valor de chave, identificador de projeto ou senha foi criado ou registrado. A regra da Decisão 04 é: chaves de desenvolvimento e produção são diferentes, e nenhuma é versionada.

| Dependência | Ambientes | Quem fornece | Onde fica | Bloqueia |
| --- | --- | --- | --- | --- |
| Projeto Supabase de desenvolvimento | Desenvolvimento | Proprietário da plataforma | Painel do Supabase | Etapa 1: autenticação e migração |
| Projeto Supabase de produção | Produção | Proprietário da plataforma | Painel do Supabase | Lançamento |
| `NEXT_PUBLIC_SUPABASE_URL` | Ambos, valores distintos | Projeto Supabase | `.env.local` (dev) e variáveis do provedor de hospedagem (prod) | Etapa 1 |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | Ambos, valores distintos | Projeto Supabase | Idem | Etapa 1 |
| `SUPABASE_SERVICE_ROLE_KEY` | Ambos, valores distintos. Somente servidor | Projeto Supabase | Idem. Nunca no navegador | Correção automática e gatilhos com chave de serviço |
| Conta OpenAI com Responses API | Ambos, chaves distintas | Proprietário da plataforma | Painel da OpenAI | Etapa 2: tutor |
| `OPENAI_API_KEY` | Ambos, valores distintos. Somente servidor | Conta OpenAI | Idem | Etapa 2 |
| `AI_MODEL` | Ambos | Proprietário, após escolha do modelo | Variáveis de ambiente | Etapa 2 |
| Instância do LiveCodes | Ambos | Pública (`livecodes.io`) ou própria (Docker) | `LIVECODES_APP_URL` | Etapa 1: editor |
| Domínio separado para a instância do LiveCodes | Produção | Proprietário | Registro de domínio | Recomendado, não bloqueia |
| Hospedagem da aplicação | Ambos | Proprietário | Provedor escolhido | Lançamento |
| Responsável pelo tratamento de dados (LGPD) e revisão jurídica | Produção | Proprietário | Documento de política de privacidade | Lançamento |
| Revisor pedagógico e instrutores | Conteúdo | Equipe de docência | Papéis em `user_roles` | Publicação de qualquer aula |

Ações que dependem de pessoas e não podem ser feitas pelo projeto:

1. Criar os dois projetos no Supabase e informar os identificadores ao desenvolvimento. Os identificadores não são segredos, mas as chaves devem ser colocadas diretamente nos ambientes, sem passar pelo chat.
2. Criar a conta OpenAI, definir o modelo e a política de uso de dados.
3. Definir o primeiro administrador e o primeiro revisor pedagógico.
4. Escolher entre a instância pública do LiveCodes e a hospedagem própria.

## 5. Riscos técnicos

| Risco | Probabilidade | Impacto | Mitigação |
| --- | --- | --- | --- |
| Limite de uso da instância pública do LiveCodes | Média | Alto | Teste de carga na Etapa 1. Hospedagem própria como plano B |
| Versão do SDK do LiveCodes quebrar a integração | Média | Médio | Versão fixada. Teste de integração antes de cada atualização |
| Política RLS mal escrita expor dados | Baixa | Alto | Suíte de 91 testes (local), a ser ampliada a cada tabela nova. Repetir no Supabase de desenvolvimento antes de produção |
| Gatilho editorial ser contornado por alteração do próprio banco | Baixa | Alto | Acesso direto ao banco restrito a administradores de infraestrutura. Registro de auditoria do Supabase |
| Custo do tutor crescer sem limite | Alta sem limite | Alto | Limite por usuário e período, com `contar_chamadas_ia` e registro de consumo |
| Dependência de um único fornecedor de IA | Média | Médio | Interface `AIProvider` e segundo adaptador antes do lançamento |
| Avaliação de instrutor virar gargalo | Média | Médio | Fila de entregas com prioridade e critérios publicados |
| Conteúdo sem revisão pedagógica adequada | Média | Alto | Fluxo editorial obrigatório, já implementado no banco |
| Editor com baixa usabilidade em celular | Alta | Médio | Experiência de celular definida no design da Etapa 1 |

### 5.1 Limitações da homologação local (2026-12-22)

- Os testes de banco rodam em PostgreSQL 16 local, com um esquema `auth` simulado. Não rodam em projeto Supabase.
- O LiveCodes foi testado no site público, não em instância própria.
- A saída SQL do LiveCodes continua sem causa identificada (ver `docs/diagnostico-saida-sql.md`).
- A integração com a OpenAI não fez nenhuma chamada real: não há chave.

## 6. Estado de verificação

Cada item abaixo está em uma única categoria. "Homologado em ambiente externo" exige evidência de execução fora da máquina local.

| Item | Implementado | Testado localmente | Homologado em ambiente externo | Pendente |
|---|---|---|---|---|
| Migrações 0001, 0002 e 0003 | Sim | Sim (91 testes SQL, incluindo 11 de RLS da preferência de tema, sem JWT real) | Não | Aplicar no Supabase de desenvolvimento e executar `docs/homologacao-preferencia-tema.md` |
| RLS de `entrega_competencias` | Sim | Sim | Não | Testar no Supabase de desenvolvimento |
| Gatilho de validação de entregas | Sim | Sim | Não | Idem |
| Auditoria de entregas | Sim | Sim | Não | Idem |
| Bloqueio de exclusão | Sim | Sim | Não | Idem |
| Adaptador OpenAI Responses | Sim | Sim (14 testes simulados) | Não | Chamada real com chave de desenvolvimento |
| LiveCodes: JavaScript, HTML, CSS, TypeScript, React, Python | Sim (no site público) | Sim, no navegador cloud | Não (site público, não instância própria) | Escolha de instância e repetição da matriz |
| LiveCodes: SQL | Não habilitado | Não comprovado | Não | Causa do silêncio ainda não identificada |
| Validação de ambiente (Zod) | Sim | Sim (9 testes) | Não | Nenhuma |
| Clientes do Supabase (navegador, servidor, administrativo) | Sim | Build compila; chave de serviço fora do bundle do cliente | Não | Conexão com o projeto de desenvolvimento |
| Identidade visual Paleta 2 (tokens, tema claro e escuro, alternância) | Sim | Sim (43 unitários do tema, 16 de navegador) | Não | Estados de interação (hover, ativo, desabilitado); persistência no perfil verificada só com repositório falso e SQL local (ver 3.3); componentes listados ainda não existem (Sidebar, Editor, Console, Tutor) |

Procedimento de homologação no Supabase: `docs/homologacao-supabase.md`.

## 7. Conformidade com a LGPD

Antes do lançamento, é preciso:

- Redigir a política de privacidade com finalidades e bases legais.
- Informar que as conversas com o tutor são enviadas à OpenAI, e onde o processamento ocorre.
- Listar subprocessadores: Supabase, OpenAI, hospedagem da aplicação e, se aplicável, hospedagem do LiveCodes.
- Implementar exportação e exclusão de dados. Histórico imutável de avaliações e pareceres exige base legal de retenção e explicação ao titular.
- Definir o responsável pelo tratamento e o canal para pedidos.

Esta lista não é parecer jurídico. Deve ser revisada por profissional habilitado.
