# Planejamento de execução

Organizado em duas etapas, conforme a Decisão 05. Cada subetapa termina com testes, verificação de responsividade, atualização de documentação e registro do que foi efetivamente implementado. Nada é marcado como concluído sem teste.

## 1. Situação

| Etapa | Escopo | Situação |
| --- | --- | --- |
| Fase 1 (documentação) | Arquitetura, decisões, modelo de dados, permissões, migração e testes | Concluída |
| Etapa 1 (MVP estrutural) | Subetapas 1A a 1G | Subetapa 1A iniciada (ver seção 4) |
| Etapa 2 (MVP pedagógico completo) | Tutor, avaliação, correção de projetos, indicadores, homologação | Não iniciada |

## 2. Matriz de decisões

| Decisão | Impacto arquitetural | Módulos afetados | Critério de aceitação | Pendências externas |
| --- | --- | --- | --- | --- |
| 01 Validação da aprendizagem | Avaliações imutáveis, entregas, estados de avaliação, verificador preparado | `avaliacao`, `competencias`, `infra/verificacao` | Teste no navegador não gera competência. Avaliação exige evidência e instrutor distinto do aluno. Competência só muda por avaliação. | Instrutores autorizados atribuídos pelo administrador |
| 02 Governança editorial | Fluxo com gatilho, versões e pareceres imutáveis | `aulas`, `revisao`, `admin` | Aula não publica sem aprovação. Administrador não pula o fluxo. Histórico completo. | Revisor pedagógico definido |
| 03 Matriz de competências | Oito dimensões, quatro níveis, pré-requisitos, separação de registros | `competencias`, `progresso`, `avaliacao` | Cada competência tem os campos exigidos. Conteúdo acessado, atividade e demonstração são registros distintos. | Redação do catálogo das oito dimensões |
| 04 Infraestrutura e IA | Ambientes separados, `AIProvider`, consumo registrado, limite por usuário | `infra/supabase`, `infra/ia`, `tutor-ia` | Chaves distintas por ambiente. Nenhuma chamada de IA no cliente. Limite e registro funcionando. | Projetos Supabase, conta OpenAI, modelo escolhido |
| 05 Entrega em duas etapas | Ordem de implementação | Todos | Etapa 1 completa antes de iniciar a Etapa 2 | Nenhuma |

## 3. Etapa 1: MVP estrutural

### 1A. Fundação do projeto

Aplicação Next.js com TypeScript, Tailwind e App Router. Validação de variáveis de ambiente com Zod, separando o que é público do que é exclusivo do servidor. Clientes do Supabase para navegador e servidor. Tokens de tema com a paleta da especificação.

**Critério.** Build passa. Variável de servidor não aparece no bundle do cliente.

### 1B. Autenticação e banco

Aplicar `0001_schema_inicial.sql` no projeto de desenvolvimento. Cadastro, login, recuperação e redefinição de senha. Perfil e configurações. Políticas de armazenamento para recursos de aulas, ainda não escritas.

**Critério.** Suíte de testes de comportamento passa no banco de desenvolvimento. Usuário cria conta, entra e sai, e acessa os próprios dados em outro navegador.

### 1C. Trilhas e mapa

Modelo de trilha com nós e arestas. Mapa interativo com estados (concluído, em andamento, bloqueado). Painel lateral por nó. Progresso persistido.

**Critério.** Próximo passo nunca é um nó com pré-requisito obrigatório pendente.

### 1D. Aulas e fluxo editorial

Renderização das aulas com a estrutura de dez etapas. Interface de autor (criar, editar, enviar para revisão), de revisor (parecer, aprovação ou devolução) e de administrador (publicação). Importador de `content/`.

**Critério.** Cada transição do fluxo funciona pela interface e é rejeitada quando não permitida. Nenhuma aula é publicada sem aprovação.

### 1E. Exercícios

Exercícios objetivos com correção no servidor a partir do gabarito protegido. Exercícios discursivos e de programação com registro de tentativa, marcada como formativa.

**Critério.** Gabarito não aparece em nenhuma resposta ao aluno. Tentativa objetiva corrigida no servidor é marcada como verificada.

### 1F. Ambiente de programação

Integração com o LiveCodes, com instância definida por `LIVECODES_APP_URL`. Modelo de projeto por aula. Salvamento de arquivos em `arquivos_projeto`.

**Critério.** HTML, CSS e JavaScript executam. A prévia atualiza. O console mostra erros. Um projeto salvo é recuperado em outro navegador. Linguagens sem runtime verificado não aparecem no seletor.

**Pendência.** Escolha entre instância pública e própria.

### 1G. Painel do aluno e painel administrativo

Dashboard com continuação, trilhas em andamento e recomendações. Área "Minha evolução" mostrando acesso, atividade e competência separadamente. Painel administrativo para trilhas, aulas, papéis e publicação.

**Critério.** Competência só aparece como demonstrada após avaliação registrada. Administrador consegue publicar aula aprovada e não consegue publicar outra.

## 4. Subetapa 1A: andamento

Esta seção será atualizada conforme a implementação avança. Itens marcados como concluídos têm teste ou verificação registrada.

- [x] Aplicação Next.js criada. Evidência: `next build` concluído (Next.js 16.5.3).
- [x] Validação de ambiente com Zod. Evidência: 9 testes em `src/infra/config/env.test.ts`. Separação em `env-publico.ts` (só `NEXT_PUBLIC_*`) e `env-servidor.ts` (importa `server-only`).
- [x] Clientes do Supabase. Evidência: `navegador.ts`, `servidor.ts` e `administrativo.ts` compilam no build. Não conectados a um projeto real: falta o projeto de desenvolvimento.
- [x] Tokens de tema. Evidência: Paleta 2 implementada em `src/ui/tema/tokens.ts` e `globals.css`, com alternância Claro/Escuro/Automático, 80 testes unitários e 16 de navegador. Estados semânticos aplicados com os valores da especificação de continuidade. Persistência do tema no perfil: código e migração 0003 implementados. Testes: 14 unitários com repositório falso, 16 SQL locais (11 de RLS, sem JWT real) e os 16 de navegador do visitante. Não aplicada em produção. Não homologada no Supabase real nem nos fluxos autenticados no navegador: a lista de verificação está em `docs/homologacao-preferencia-tema.md`. Pendências: estados de interação (hover, ativo, desabilitado) e execução da lista de verificação quando houver projeto de desenvolvimento. Ver `docs/identidade-visual.md`.
- [x] Build verificado. Evidência: build limpo com valores de teste. A chave de serviço (valor de teste distintivo) não aparece em nenhum arquivo de `.next`. Teste negativo: componente de cliente que importa o cliente administrativo faz o build falhar pelo `server-only`.

## 5. Etapa 2: MVP pedagógico completo

**2A. Tutor de IA.** Rota de API com validação, contexto estruturado, cinco modos, escala de assistência e limite de uso. Adaptador OpenAI em `infra/ia/`.

**2B. Análise contextual de código.** Tutor recebe arquivos, erros e log real do console. Distingue sintaxe, lógica, arquitetura e boas práticas.

**2C. Modo socrático e desafios.** Perguntas orientadoras e desafios compatíveis com o nível do aluno.

**2D. Avaliação de competências.** Interface de instrutor para entregas e avaliações. Fila de entregas. Histórico individual de evolução.

**2E. Correção de projetos.** Briefing, requisitos, critérios e entrega formal.

**2F. Indicadores.** Painel administrativo com uso, progresso e consumo de IA.

**2G. Histórico de aprendizagem.** Linha do tempo de acessos, atividades e avaliações.

**2H. Segurança e homologação.** Auditoria de dependências, revisão das políticas RLS, testes de carga, testes de segurança do tutor (tentativas de obter gabarito ou solução completa sem passar pelos níveis) e revisão de conformidade com a LGPD.

## 6. Próximas decisões do proprietário

1. Criar os projetos Supabase de desenvolvimento e produção e informar os identificadores.
2. Criar a conta OpenAI e escolher o modelo.
3. Definir o primeiro administrador e o primeiro revisor pedagógico.
4. Escolher entre a instância pública e a própria do LiveCodes.
5. Designar a equipe docente responsável pela revisão de conteúdo.
