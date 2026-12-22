# Modelo de dados

O esquema completo está em `supabase/migrations/0001_schema_inicial.sql`. Este documento explica as decisões de modelagem. Em caso de divergência, o SQL prevalece.

## 1. Mapa das entidades

```
auth.users ── profiles
     └── user_roles (aluno | autor | revisor_pedagogico | instrutor | administrador)

Conteúdo e fluxo editorial
  trilhas ── modulos ── aulas ──┬── versoes_aula            (snapshot, imutável)
       │                        ├── revisoes_pedagogicas    (parecer, imutável)
       │                        ├── eventos_editoriais      (transições, imutável)
       │                        ├── recursos_aula
       │                        └── exercicios ── gabaritos_exercicio (restrito)
       └── nos_roadmap ── arestas_roadmap (pré-requisitos de nós)
              └── aulas.no_id

Atividade e avaliação (separadas)
  acessos_aula                  conteúdo acessado
  tentativas_exercicio          atividade realizada
  projetos ── arquivos_projeto
           └── entregas_projeto ──┐
  avaliacoes (imutável) ─────────┘  competência demonstrada, por avaliação de instrutor
  entrega_competencias ──────────── entrega de competência para avaliação (0002)
       └── auditoria_entregas        trilha de eventos da entrega (imutável, 0002)

Matriz de competências
  competencias (8 dimensões) ── competencias_pre_requisito
  competencias_no ── nos_roadmap
  competencias_usuario          estado atual, escrito só por gatilho

Progresso e tutor
  matriculas, progresso_aprendizagem (acesso ao roadmap)
  conversas_tutor ── mensagens_tutor
  consumo_ia (imutável)
  certificados
```

## 2. Decisões de modelagem

### 2.1 Conteúdo acessado, atividade e competência são registros diferentes

Decisão 03 exige separar três coisas que costumam ser confundidas:

- **Conteúdo acessado** é `acessos_aula`. Registra que o aluno abriu a aula. Não gera domínio.
- **Atividade realizada** é `tentativas_exercicio` e `entregas_projeto`. Registra o que o aluno fez. Não gera domínio.
- **Competência demonstrada** é `avaliacoes`, registro feito por instrutor com evidência e justificativa. É o único caminho para `competencias_usuario`.

Nenhum gatilho ou rotina cria avaliação a partir de acesso ou de tentativa automática. Tentativas de exercícios objetivos podem ser corrigidas no servidor, mas a correção gera tentativa, não avaliação de competência.

### 2.2 Estado da aula e versões

`aulas.estado` segue o fluxo da Decisão 02. `aulas.versao_atual` é incrementada por gatilho a cada alteração de título, objetivos, conteúdo ou modelo de playground. Cada versão fica em `versoes_aula`, com snapshot completo do conteúdo.

Pareceres (`revisoes_pedagogicas`) referenciam `numero_versao`. Um parecer só vale para a versão em que foi dado. Se o conteúdo muda depois, a aprovação deixa de valer e a aula precisa de novo parecer.

### 2.3 Histórico imutável

Cinco tabelas são registros de histórico: `versoes_aula`, `eventos_editoriais`, `revisoes_pedagogicas`, `avaliacoes` e `consumo_ia`. Elas têm gatilho que rejeita `UPDATE` e `DELETE`, e isso vale inclusive para a chave de serviço. Para corrigir um erro, o caminho é registrar um novo fato, não alterar o anterior.

As chaves estrangeiras que apontam para aulas e avaliações usam `on delete restrict`. Aulas não são apagadas. Devem ser arquivadas, o que ainda não tem campo próprio nesta versão.

### 2.4 Pré-requisitos de nós e de competências

Pré-requisitos de nós do roadmap estão em `arestas_roadmap`. Pré-requisitos de competências estão em `competencias_pre_requisito`. Os dois são tratados por gatilho ou por validação no servidor. Ciclos não são impedidos pelo banco. Serão verificados na publicação de trilhas.

### 2.5 Gabarito separado

`gabaritos_exercicio` não é legível por aluno. Autor da aula, revisor, instrutor e administrador têm acesso. A correção automática acontece no servidor, com a chave de serviço.

### 2.6 Verificação de código

`tentativas_exercicio.verificada_no_servidor` indica se o resultado foi confirmado no servidor. Testes executados no navegador ficam com `false`. A coluna existe desde já para a futura integração com `VerificadorDeCodigo`, mas nenhuma execução ocorre nesta versão.

### 2.7 Projetos e entregas

Projetos e modelos usam a mesma tabela, diferenciados por `e_modelo` e `publicado_por_admin`. Um aluno pode ler um modelo, mas não alterá-lo. Uma entrega (`entregas_projeto`) é o registro formal enviado para avaliação. Avaliações podem apontar para entrega ou para tentativa, e uma delas é obrigatória.

### 2.8 Consumo de IA

`consumo_ia` registra cada chamada ao fornecedor: provedor, modelo, tokens de entrada e saída, status e código de erro. A função `contar_chamadas_ia` alimenta o limite de uso por usuário e período. Os limites em si ficam em configuração do servidor.

### 2.9 Entrega por competência (migração 0002)

`entrega_competencias` é a entrega de um aluno para uma competência, com `evidence` (array JSONB, não vazio), `status` (`pending`, `under_review`, `approved`, `needs_revision`), `reviewer_id`, `feedback`, `submitted_at`, `reviewed_at`. Os nomes de campos seguem o contrato em inglês da Pendência 03; o restante do esquema segue o português.

Relacionamentos: `user_id` (aluno), `competency_id` (matriz de competências), `project_id` (opcional, projeto), `reviewer_id` (instrutor ou administrador). Índices em aluno, competência, projeto e situação.

Regras de integridade, aplicadas por restrições da tabela e pelo gatilho `aoEscreverEntrega`:

- Criação só pelo próprio aluno, com estado `pending`, sem avaliador, parecer ou data de avaliação.
- Aluno altera evidência e projeto apenas enquanto a entrega está em `pending` ou `under_review`. Não altera avaliador, parecer ou data de avaliação, em nenhum estado.
- Um instrutor assume a entrega (`pending` para `under_review`) e fica registrado como avaliador. Só ele conclui.
- Conclusão (`approved` ou `needs_revision`) exige parecer de pelo menos 10 caracteres e grava `reviewed_at`.
- `approved` é final. Reenvio após `needs_revision` volta a `pending` e exige evidência.
- Quem avalia não pode ser o dono da entrega.

Auditoria: `auditoria_entregas` registra criação, mudança de estado, registro de avaliação e alteração de evidência. Gatilhos impedem `UPDATE` e `DELETE` nessa tabela, inclusive para a chave de serviço. `entrega_competencias` também não pode ser excluída (gatilho `aoExcluirEntrega`).

### 2.10 Preferência de tema (migração 0003)

Coluna `profiles.theme_preference`, com valores `light`, `dark` e `system` (padrão `system`) e `check`. Adicionada sem alterar linhas existentes além do padrão, e sem alterar políticas. Só o próprio usuário altera a coluna, pela política `perfil_atualizacao_dono`. A leitura segue `perfil_leitura`, que permite a administradores ler o perfil e, portanto, a preferência de qualquer usuário. Administradores não alteram a preferência de outros usuários, pois não há política de UPDATE para eles. Não há política de INSERT nem de DELETE em `profiles`, então usuários não criam nem excluem perfis. Visitantes sem sessão não leem nem alteram. Regras de sincronização em `docs/identidade-visual.md`, seção 4.1. Análise completa em `docs/homologacao-preferencia-tema.md`.

## 3. Pendências do modelo

1. **Entrega e competências. Implementada localmente (migração 0002), não homologada no Supabase.** A tabela existe e liga a entrega à competência. Falta o gatilho que grava `aguardando_avaliacao` em `competencias_usuario`. Ver `lacunas-e-riscos.md`, item 3.1.
2. **Arquivamento de aulas.** Não há campo de arquivamento. Hoje a única saída é não publicar.
3. **Versionamento de trilhas e nós.** Só aulas têm histórico. Alterações estruturais em trilhas não são versionadas nesta versão.
4. **Retenção.** Mensagens do tutor têm prazo proposto de 90 dias, sem tarefa agendada ainda.
5. **Índices.** Criados só para as consultas previstas. Os demais devem ser medidos depois.
6. **Gatilho de `atualizado_em`.** Só existe em `aulas`.
7. **Catálogo de competências.** A estrutura está pronta. O conteúdo das oito dimensões precisa ser redigido e revisado.
