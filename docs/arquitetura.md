# Arquitetura

Versão revisada após a Atualização Oficial das Decisões. Mudanças principais: fluxo editorial com aprovação obrigatória, avaliação de competências separada da atividade, fornecedor de IA definido (OpenAI, Responses API) atrás de uma interface, dois ambientes isolados e entrega em duas etapas.

## 1. Visão geral

Três partes se comunicam por contratos explícitos:

1. **Aplicação web** em Next.js (App Router). Renderiza páginas, expõe rotas de servidor e concentra a lógica de negócio.
2. **Supabase**: autenticação, PostgreSQL, armazenamento e RLS. É a fonte de verdade para usuários, conteúdo, histórico e progresso.
3. **Serviços externos**: LiveCodes, que executa código no navegador do aluno, e OpenAI, acessada somente pelo servidor.

O código do aluno nunca roda no servidor da plataforma. O servidor recebe os arquivos do projeto quando o aluno salva, e o texto de erros e logs quando ele pede ajuda ao tutor.

## 2. Ambientes

Decisão 04: desenvolvimento e produção são ambientes independentes.

| Item | Desenvolvimento | Produção |
| --- | --- | --- |
| Projeto Supabase | Separado | Separado |
| Chaves do Supabase | Próprias | Próprias, nunca reutilizadas |
| Chave da OpenAI | Própria | Própria |
| Instância do LiveCodes | Pública ou local | Pública ou própria, em domínio separado |
| Dados | Fictícios, gerados por script | Reais |
| Migrações | Aplicadas primeiro aqui | Aplicadas após validação em desenvolvimento |

Nenhuma chave é versionada. Cada ambiente recebe as suas pelas variáveis do próprio provedor de hospedagem ou por `.env.local` na máquina de desenvolvimento.

## 3. Camadas e módulos

Regras de negócio, interface, autenticação e integração com IA não se misturam.

| Camada | Responsabilidade | Pode importar |
| --- | --- | --- |
| `ui/` | Componentes visuais, sem regra de negócio | `ui/`, tipos de `modules/` |
| `app/` | Rotas, páginas e chamada de serviços | `modules/`, `infra/`, `ui/` |
| `modules/*` | Regras de negócio: fluxo editorial, avaliação, pré-requisitos, escala do tutor, limites de uso | `modules/shared/` e tipos |
| `infra/` | Clientes do Supabase, adaptadores de IA, verificador de código | Bibliotecas externas |

### 3.1 Interfaces de integração

**`AIProvider`** (em `infra/ia/`). Único ponto de contato com fornecedores de IA. O módulo `tutor-ia` depende só desta interface.

```ts
interface AIProvider {
  gerar(entrada: EntradaModelo): Promise<RespostaModelo>;
}
```

O primeiro adaptador usa a OpenAI Responses API, em `src/infra/ia/openai-responses.ts`. A troca de fornecedor é uma nova implementação, sem alteração em `modules/`.

Verificação de 2026-12-22: SDK `openai` fixado em 7.80.0. Modelo lido de `AI_MODEL`, sem valor fixado no código. Parâmetros: `model`, `instructions`, `input`, `max_output_tokens`, `store: false`, `safety_identifier` (hash do identificador interno) e `text.format` com `json_schema` estrito. Os 14 testes do adaptador usam `fetch` simulado. Nenhuma chamada real foi feita. Detalhes e limitações em `docs/auditoria-openai.md`.

**`VerificadorDeCodigo`** (em `infra/verificacao/`). Preparado para a execução de testes em infraestrutura isolada no servidor (Decisão 01). Nesta versão, só existe a interface e uma implementação que retorna `pendente`. Nenhuma execução acontece no servidor.

```ts
interface VerificadorDeCodigo {
  verificar(entrega: EntregaCodigo, testes: Teste[]): Promise<ResultadoVerificacao>;
}
```

## 4. Módulos de domínio

- **auth**: cadastro, login, recuperação, sessão e leitura de papéis.
- **trilhas**: trilhas, nós, pré-requisitos e geração do mapa.
- **aulas**: estrutura pedagógica de dez etapas e fluxo editorial (rascunho, em revisão, aprovado, publicado, revisão necessária).
- **revisao**: pareceres pedagógicos sobre versões específicas.
- **avaliacao**: entregas, avaliações de instrutor, estados de competência e histórico de evolução.
- **competencias**: matriz de oito dimensões, níveis de domínio e pré-requisitos entre competências.
- **progresso**: acesso às aulas e estado dos nós do roadmap. Não gera domínio de competência.
- **playground**: modelos de projeto, salvamento de arquivos e configuração do LiveCodes.
- **tutor-ia**: contexto estruturado, cinco modos, escala de assistência em cinco níveis e limites de uso.
- **projetos**: laboratório, briefings, entregas.
- **admin**: cadastro de conteúdo, gestão de papéis e indicadores.

## 5. Fluxos principais

### 5.1 Fluxo editorial de uma aula

1. Um autor cria a aula. Ela nasce como rascunho, versão 1.
2. O autor envia para revisão. A aula passa a "em revisão".
3. Um revisor pedagógico, diferente do autor, registra parecer sobre a versão atual:
   - **Aprovada**: a aula pode avançar para aprovada.
   - **Devolvida**: a aula volta ao rascunho, com o parecer como orientação.
4. Um administrador publica a aula aprovada.
5. Alterações de conteúdo após a publicação geram nova versão e colocam a aula em "revisão necessária", que retorna ao fluxo em revisão. A versão publicada continua acessível até a nova aprovação.

Todas as transições passam por gatilho no banco. Nenhum papel, inclusive administrador e chave de serviço, consegue publicar sem aprovação. O histórico de versões, pareceres e transições é imutável.

### 5.2 Avaliação de competência

1. O aluno realiza atividades: exercícios e entregas de projetos. Cada tentativa é registrada.
2. Atividades objetivas podem ser corrigidas automaticamente no servidor, a partir do gabarito protegido.
3. Projetos e competências práticas vão para avaliação de um instrutor autorizado.
4. O instrutor registra a avaliação com estado, nível proposto, evidências e justificativa. Avaliador, data e evidências ficam gravados.
5. Uma avaliação aprovada atualiza o estado atual da competência. Uma avaliação não é alterada depois de registrada. Uma nova avaliação cria novo registro.
6. Competência avançada só pode ser aprovada depois dos pré-requisitos.

Nenhuma visualização de aula e nenhuma execução de código no navegador geram domínio de competência.

### 5.3 Executar código e salvar

1. O aluno edita os arquivos no LiveCodes. Prévia e console são do próprio LiveCodes.
2. Ao salvar, a aplicação grava os arquivos em `arquivos_projeto`, com data da última edição.
3. Testes executados no navegador são registrados como formativos (`verificada_no_servidor = false`).

### 5.3.1 Entrega de competência (migração 0002)

Autorização, como implementada no banco:

1. O aluno cria a entrega para si, em `pending`, com evidência.
2. O instrutor (papel `instrutor`) ou o administrador (papel `administrador`) assume a entrega. Fica gravado como avaliador.
3. O avaliador conclui como `approved` ou `needs_revision`, com parecer de pelo menos 10 caracteres. Só o avaliador que assumiu conclui.
4. O aluno pode reenviar após `needs_revision`. `approved` é final.

Políticas RLS: leitura pelo dono ou por instrutor e administrador; criação só pelo dono; atualização pelo dono (com limites de campo) ou pela equipe. Exclusão não é permitida a ninguém. Testes: suíte `supabase/testes/04_entregas.sql`, com 75 testes no total da suíte local.

### 5.4 Tutor de IA

1. `POST /api/tutor` valida a entrada com Zod: trilha, aula, modo, nível, arquivos, erros e histórico recente.
2. `tutor-ia` verifica o limite de uso do usuário com `contar_chamadas_ia`. Se o limite foi atingido, registra `limite_atingido` e responde com aviso.
3. O módulo monta o contexto estruturado e chama `AIProvider`.
4. A chamada é registrada em `consumo_ia` com provedor, modelo, tokens e status. Erros são registrados com código.
5. A resposta é salva em `mensagens_tutor` pelo prazo de retenção definido.

O tutor começa no nível 1. Só avança quando o aluno pede. O contexto recebe o log real do console, nunca um resultado inventado pelo modelo.

## 6. Segurança

- **Chaves**: `SUPABASE_SERVICE_ROLE_KEY` e `OPENAI_API_KEY` só são lidas em código de servidor. O build deve falhar se alguma aparecer em código do cliente.
- **Autorização**: RLS em todas as tabelas, papéis em `user_roles` e função `tem_papel` com `security definer` e `search_path` fixo.
- **Regras críticas no banco**: fluxo editorial, imutabilidade do histórico, evidência obrigatória em avaliações e pré-requisitos de competência ficam em gatilhos, que valem para qualquer chamador.
- **Entrada**: Zod em todas as rotas e ações de servidor.
- **XSS**: aulas são Markdown, renderizado com sanitização explícita.
- **Isolamento**: o LiveCodes roda em iframe. A recomendação é hospedar a instância em domínio separado da plataforma.
- **Limite do tutor**: por usuário e por período, com registro de consumo.
- **Testes de segurança**: a suíte em `supabase/testes/` verifica RLS, fluxo editorial, avaliações, entregas, auditoria e imutabilidade. Deve ser executada antes de cada migração. Passa em PostgreSQL 16 local; a homologação no Supabase ainda está pendente.
- **Chaves no cliente**: `SUPABASE_SERVICE_ROLE_KEY` e `OPENAI_API_KEY` não têm prefixo `NEXT_PUBLIC_` e não são lidas em componentes de cliente. O repositório não contém valores reais. Modelo de variáveis: `.env.example`.

## 7. Estrutura de pastas

```
src/
├── app/
│   ├── (publico)/            página inicial, cadastro, login, recuperação
│   ├── (aluno)/              painel, minha evolução, trilhas, aulas, projetos, perfil
│   ├── (autor)/              criação e edição de aulas
│   ├── (revisao)/            fila de revisão pedagógica
│   ├── (instrutor)/          entregas e avaliações
│   ├── (admin)/              publicação, papéis e indicadores
│   └── api/tutor/route.ts    entrada do tutor
├── modules/
│   ├── shared/
│   ├── auth/ trilhas/ aulas/ revisao/ avaliacao/ competencias/
│   ├── progresso/ playground/ tutor-ia/ projetos/ admin/
├── infra/
│   ├── supabase/             clientes (navegador, servidor, administrativo)
│   ├── ia/                   AIProvider e adaptador OpenAI
│   └── verificacao/          VerificadorDeCodigo (preparado, sem execução)
└── ui/
    ├── tema/
    └── componentes/
content/                      estrutura de trilhas e aulas (JSON e Markdown), importado para o banco
supabase/
├── migrations/               0001_schema_inicial.sql, 0002_entrega_competencias.sql
└── testes/                   suíte de comportamento, script de execução e verificar_estado.sql
```

## 8. Dependências previstas

| Pacote | Finalidade |
| --- | --- |
| `next`, `react`, `typescript` | Aplicação |
| `tailwindcss` | Estilo |
| `@supabase/supabase-js`, `@supabase/ssr` | Acesso ao Supabase |
| `livecodes` | Playground (MIT) |
| `zod` | Validação |
| `react-markdown` com sanitização | Renderização das aulas |
| `openai` | Cliente da Responses API, usado só em `infra/ia/` |
| `vitest`, `@playwright/test` | Testes unitários e de fluxo |

Versões serão fixadas na Etapa 1.
