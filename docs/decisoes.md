# Registro de decisões técnicas

Cada decisão tem status. "Aceita" significa que pode ser implementada. "Aceita com validação pendente" significa que a escolha foi feita, mas um teste técnico precisa confirmá-la antes de a funcionalidade depender dela.

---

## ADR-001: usar o LiveCodes SDK como ambiente de programação

**Status:** aceita com validação pendente (teste de integração na FASE 6).

**Contexto.** A especificação pede um ambiente com editor, prévia, console e múltiplas linguagens, e recomenda avaliar o LiveCodes SDK antes de reconstruir o mecanismo de execução.

**Fatos verificados em documentação pública:**
- O SDK é o pacote npm `livecodes`, sem dependências, e pode ser carregado por CDN.
- O pacote oferece integração para React, além de JavaScript e TypeScript puros.
- A função `createPlayground` cria o playground em um contêiner. Há métodos para controlar e comunicar com o playground em tempo de execução.
- A licença é MIT, o que permite uso comercial, modificação e hospedagem própria.
- O projeto informa suporte a dezenas de linguagens e frameworks, e a execução ocorre no navegador.
- Há uma opção de carregar uma instância específica do aplicativo (`appUrl`), o que permite apontar para uma instância hospedada pela própria plataforma.

**Decisão.** Usar o SDK com uma instância hospedada pela equipe, configurada por `LIVECODES_APP_URL`. A alternativa de hospedagem própria por Docker fica documentada como caminho de migração.

**Pendências de validação (FASE 6):**
- Confirmar, em teste real, quais linguagens executam no navegador sem servidor. A especificação exige que nenhuma linguagem seja apresentada como executável sem runtime funcional. Python, TypeScript, React e SQL só entram no catálogo depois desse teste.
- Confirmar como ler e restaurar os arquivos do projeto pelo SDK, para o salvamento em `project_files`.
- Confirmar o comportamento do console e dos testes automáticos, se o recurso for usado nos exercícios.
- Confirmar a política de uso da instância pública do LiveCodes. Para uso intensivo, a hospedagem própria pode ser obrigatória.

**Alternativas descartadas.** Construir um executor próprio com iframe e sandbox aumentaria o escopo de segurança e manutenção sem ganho pedagógico no MVP.

---

## ADR-002: editor próprio apenas quando o LiveCodes não bastar

**Status:** aceita.

**Decisão.** O MVP usa o editor do próprio LiveCodes. Monaco ou CodeMirror só entram se houver necessidade de um editor fora do playground, por exemplo para um exercício de múltipla escolha com trechos de código ou para uma área de anotações do aluno. Essa escolha será revisitada na FASE 5.

**Motivo.** Dois editores de código no mesmo produto exigem dois conjuntos de atalhos, temas e comportamentos de salvamento para manter.

---

## ADR-003: Next.js com App Router

**Status:** aceita.

**Motivo.** A especificação pede renderização de servidor para proteger rotas, leitura de sessão no servidor e rotas de API para o tutor. O App Router separa bem layouts por perfil de acesso (público, aluno, administrador).

---

## ADR-004: Supabase para autenticação, banco e armazenamento

**Status:** aceita.

**Motivo.** A especificação pede RLS, e o Supabase traz RLS sobre PostgreSQL, autenticação por e-mail e senha, recuperação de senha e armazenamento com políticas. Reduz a quantidade de infraestrutura própria.

**Riscos.** Dependência de um fornecedor. A camada `infra/supabase/` isola os clientes, e o esquema SQL é versionado em `supabase/migrations/`, o que facilita a migração para outro PostgreSQL se necessário.

---

## ADR-005: fornecedor de IA atrás de uma interface própria

**Status:** aceita. Fornecedor inicial definido pela Decisão 04: OpenAI, pela Responses API.

**Decisão.** O módulo `tutor-ia` depende de uma interface `ModeloDeLinguagem` com um método de geração que recebe mensagens e retorna texto. Cada fornecedor é um adaptador em `infra/ia/`, selecionado por `AI_PROVIDER`.

**Pendências que permanecem.** Confirmar na documentação oficial da OpenAI os parâmetros atuais da Responses API antes da implementação, porque a API evolui. Definir o modelo (`AI_MODEL`) e a política de uso de dados da conta, que afeta a conformidade com a LGPD. Ver `lacunas-e-riscos.md`, seção 4.

---

## ADR-006: regras pedagógicas no servidor, não na interface

**Status:** aceita.

**Decisão.** A escala de assistência, o limite de requisições e a verificação de pré-requisitos são decididos no servidor. A interface apenas mostra o resultado.

**Motivo.** Se essas regras estiverem só no cliente, um aluno pode pular etapas ou pedir a solução completa sem passar pelos níveis anteriores.

---

## ADR-007: conteúdo versionado em arquivos e espelhado no banco

**Status:** aceita.

**Decisão.** Trilhas, aulas e projetos são escritos em arquivos (JSON para estrutura, Markdown para texto) dentro de `content/`, validados no build. O banco guarda a cópia publicada, usada pela aplicação, e a área administrativa edita essa cópia.

**Motivo.** Permite revisão por pares em controle de versão, reverter alterações e testar o conteúdo antes da publicação. A área administrativa continua sendo a forma de publicar sem acesso ao repositório.

**Resolvida na revisão 2.** O banco é a fonte de verdade do estado editorial e do histórico. A Decisão 02 exige versões, pareceres e transições registrados, o que só é garantido no banco. Os arquivos em `content/` passam a ser o formato de importação e exportação, para revisão em controle de versão. Um importador grava no banco como rascunho, e nada entra em publicação sem o fluxo editorial.

---

## ADR-008: não executar código do aluno no servidor

**Status:** aceita.

**Decisão.** Toda execução de HTML, CSS, JavaScript e das demais linguagens acontece no navegador, por meio do LiveCodes. Testes automáticos de exercícios seguem a mesma regra, com a ressalva de confiabilidade descrita em `lacunas-e-riscos.md`.

**Motivo.** Executar código arbitrário no servidor exige contêineres isolados, limites de CPU, memória e rede, e tem custo operacional alto. A especificação proíbe essa execução no servidor principal, e a decisão atende ao requisito sem criar um serviço de sandbox nesta fase.

---

## ADR-009: validação formativa no navegador e avaliação por instrutor (Decisão 01)

**Status:** aceita. Decisão oficial.

**Decisão.** Testes executados no navegador do aluno têm finalidade formativa. Não comprovam sozinhos o domínio de competências práticas. Questões objetivas e atividades conceituais podem ter correção automática no servidor, com critérios e respostas protegidos. Projetos e competências que dependem de demonstração de programação passam por avaliação de instrutor autorizado.

Estados de avaliação: não iniciado, em andamento, aguardando avaliação, aprovado e necessita revisão. Cada avaliação registra avaliador, data, evidências e justificativa.

**Preparação para o futuro.** A interface `VerificadorDeCodigo` existe em `infra/verificacao/`, com uma implementação que retorna `pendente`. A execução isolada no servidor fica para quando houver infraestrutura própria.

**Impacto arquitetural.** Tabelas `avaliacoes` (imutável), `entregas_projeto`, `tentativas_exercicio.verificada_no_servidor`, e o gatilho que atualiza `competencias_usuario` somente a partir de avaliações.

**Pendência.** A interface de avaliação de instrutor e a fila de entregas entram na Etapa 2. A tabela que liga entregas às competências está em `lacunas-e-riscos.md`, item 3.1.

---

## ADR-010: governança editorial com aprovação obrigatória (Decisão 02)

**Status:** aceita. Decisão oficial.

**Decisão.** Nenhuma aula é publicada sem aprovação pedagógica de professor ou instrutor autorizado. Estados: rascunho, em revisão, aprovado, publicado e revisão necessária. Papéis separados para autor, revisor pedagógico e administrador. O administrador não ignora o processo de aprovação. O histórico registra versões, autor, revisor, datas e alterações.

**Implementação.** A regra é aplicada por gatilho no banco (`controlar_fluxo_editorial`), que vale para qualquer chamador, inclusive a chave de serviço. Transições fora do diagrama são rejeitadas. Aprovação exige parecer de revisor diferente do autor, sobre a versão atual. Publicação exige aprovação e papel de administrador.

**Impacto arquitetural.** Tabelas `versoes_aula`, `revisoes_pedagogicas` e `eventos_editoriais`, todas imutáveis. Módulo `aulas` e novo módulo `revisao`.

**Verificação.** Casos específicos na suíte em `supabase/testes/`, incluindo tentativas de autoaprovação, aprovação por administrador sem parecer, parecer em nome de outra pessoa e publicação direta.

---

## ADR-011: matriz de competências com oito dimensões e quatro níveis (Decisão 03)

**Status:** aceita. Decisão oficial.

**Decisão.** Oito dimensões: pensamento computacional, lógica de programação, desenvolvimento web, programação, engenharia de software, banco de dados, inteligência artificial e autonomia tecnológica. Cada competência tem identificador, nome, descrição, dimensão, objetivos, critérios, evidências esperadas e pré-requisitos. Quatro níveis de domínio: introdução, compreensão, aplicação e autonomia.

Conteúdo acessado, atividade realizada e competência demonstrada são registros separados. Domínio não é atribuído por visualização de aula nem por execução de código.

**Impacto arquitetural.** Tabelas `competencias`, `competencias_pre_requisito`, `competencias_no`, `competencias_usuario` e `avaliacoes`, além de `acessos_aula` para o conteúdo acessado.

**Pendência.** Redigir o conteúdo das oito dimensões com a equipe docente. A estrutura está pronta, mas o catálogo ainda não existe.

---

## ADR-012: infraestrutura Supabase com ambientes independentes e fornecedor de IA atrás de interface (Decisão 04)

**Status:** aceita. Decisão oficial.

**Decisão.** Supabase como infraestrutura principal. O proprietário da plataforma cria e controla os projetos. Ambientes de desenvolvimento e produção são independentes, sem reutilização de chaves. Migrações SQL, políticas RLS, autenticação e armazenamento são preparados no repositório. Fornecedor inicial de IA: OpenAI, pela Responses API. Todas as chamadas de IA ocorrem no servidor, por meio da interface `AIProvider`. Há controle de utilização, limite por usuário, tratamento de erros e registro de consumo.

**Impacto arquitetural.** Interface `AIProvider` em `infra/ia/`. Tabelas `consumo_ia` (imutável) e `conversas_tutor`, além da função `contar_chamadas_ia`.

**Dependências externas.** Lista completa em `lacunas-e-riscos.md`, seção 4. Nenhuma chave, identificador de projeto ou senha foi criado nem registrado pelo projeto.

---

## ADR-013: entrega em duas etapas (Decisão 05)

**Status:** aceita. Decisão oficial.

**Etapa 1 (MVP estrutural):** interface, cadastro e login, painel, trilhas, mapas, conteúdos iniciais, exercícios, editor, prévia, console, salvamento de projetos, banco de dados, painel administrativo e fluxo editorial.

**Etapa 2 (MVP pedagógico completo):** tutor de IA, análise contextual de código, modo socrático, desafios, avaliação de competências, correção de projetos, indicadores, histórico de aprendizagem e testes de segurança e homologação.

**Impacto no planejamento.** Ver `planejamento.md`.
