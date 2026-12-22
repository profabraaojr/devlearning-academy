# Permissões e fluxos de estado

Este documento resume quem pode fazer o quê. A fonte definitiva é o SQL em `supabase/migrations/0001_schema_inicial.sql`. Em caso de divergência, o SQL prevalece e este documento deve ser corrigido.

## 1. Papéis

| Papel | Quem é | Como é atribuído |
| --- | --- | --- |
| `aluno` | Qualquer pessoa cadastrada | Automático no cadastro |
| `autor` | Quem escreve aulas e exercícios | Por administrador |
| `revisor_pedagogico` | Quem aprova o conteúdo | Por administrador |
| `instrutor` | Instrutor autorizado a avaliar entregas | Por administrador |
| `administrador` | Gestão da plataforma | Inserção manual no primeiro ambiente, depois por administrador |

Um usuário pode acumular papéis. Um autor não pode revisar a própria aula, nem um instrutor avaliar a si mesmo.

## 2. Estados editoriais de uma aula

```mermaid
stateDiagram-v2
    [*] --> rascunho
    rascunho --> em_revisao: autor envia
    em_revisao --> rascunho: revisor devolve
    em_revisao --> aprovado: revisor aprova (parecer de outro revisor)
    aprovado --> publicado: administrador publica
    aprovado --> rascunho: autor altera conteúdo
    publicado --> revisao_necessaria: autor altera conteúdo
    publicado --> aprovado: administrador despublica
    revisao_necessaria --> em_revisao: autor envia
    revisao_necessaria --> rascunho: autor reescreve
```

Regras que valem para qualquer chamador, inclusive a chave de serviço:

- Transição fora deste diagrama é rejeitada.
- Aprovação exige parecer favorável de revisor diferente do autor, sobre a versão atual.
- Publicação exige estado aprovado.
- Alterar conteúdo gera nova versão. A aula nunca fica publicada com conteúdo não aprovado: a versão publicada permanece visível até nova aprovação, e o estado muda para "revisão necessária".

## 3. Estados de avaliação de competências

```mermaid
stateDiagram-v2
    [*] --> nao_iniciado
    nao_iniciado --> em_andamento: aluno inicia atividades
    em_andamento --> aguardando_avaliacao: entrega enviada
    aguardando_avaliacao --> aprovado: instrutor aprova
    aguardando_avaliacao --> necessita_revisao: instrutor devolve
    necessita_revisao --> em_andamento: aluno reenvia
    aprovado --> [*]
```

Observação: `aguardando_avaliacao` ainda não é gravado pelo banco, porque falta a tabela que liga entregas às competências (ver `lacunas-e-riscos.md`, item 3.1).

## 4. Matriz de permissões

Legenda: **L** leitura, **E** escrita, **—** sem acesso. Quando há condição, ela aparece entre parênteses.

| Recurso | Aluno | Autor | Revisor | Instrutor | Administrador |
| --- | --- | --- | --- | --- | --- |
| Trilhas, nós, módulos (publicados) | L | L | L | L/E | L/E |
| Aula publicada | L | L | L | L | L |
| Aula em outro estado | — | L (própria), E (própria, sem aprovar) | L (em revisão) | — | L/E (sem ignorar fluxo) |
| Versões e eventos editoriais | — | L (próprias) | L | — | L |
| Parecer pedagógico | — | L (da própria aula) | E (de outra pessoa) | — | L |
| Aprovar aula | — | — | E (aula de outro autor, em revisão) | — | — |
| Publicar aula | — | — | — | — | E (somente aprovada) |
| Gabarito de exercício | — | L/E (das próprias aulas) | L | L | L/E |
| Exercício de aula publicada | L | L | L | L | L |
| Tentativas de exercício | L/E (próprias) | — | — | L | L |
| Projetos de outros alunos | — | — | — | — | — |
| Modelos de projeto publicados por administrador | L | L | L | L | L |
| Entregas de projeto | L/E (próprias) | — | — | L | L |
| Avaliações | L (próprias) | — | — | L/E (exceto próprias) | L/E |
| Matriz de competências | L | L | L | L | L/E |
| Estado de competência | L (próprio) | — | — | L | L |
| Progresso de trilha | L (próprio) | — | — | — | L |
| Tutor: conversas e mensagens | L/E (próprias) | — | — | — | — |
| Consumo de IA | L (próprio) | — | — | — | L |
| Papéis de usuário | L (próprio) | L (próprio) | L (próprio) | L (próprio) | L/E |

## 5. Quem escreve o quê no banco

Gravações feitas somente pelo servidor, com a chave de serviço, depois de validar a regra de negócio:

- `progresso_aprendizagem`
- `consumo_ia`
- `certificados`
- `competencias_usuario` (também gravado pelo gatilho após avaliação)

Gravações feitas somente por gatilho, sem possibilidade de escrita direta:

- `versoes_aula`, `eventos_editoriais`, `revisoes_pedagogicas` (com validação de papel)
- `avaliacoes` (com validação de papel e pré-requisitos)

Registros de histórico (`versoes_aula`, `eventos_editoriais`, `revisoes_pedagogicas`, `avaliacoes`, `consumo_ia`) não podem ser alterados nem apagados, por nenhum chamador.

## 6. Verificação

Cada linha das regras acima tem caso de teste em `supabase/testes/02_dados_e_testes.sql`. Para executar:

```bash
sudo -u postgres bash supabase/testes/executar.sh
```

A execução mais recente registrou 38 casos aprovados e nenhum falhou, em PostgreSQL 16 com esquema `auth` simulado.
