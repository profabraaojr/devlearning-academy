# Homologação da preferência de tema no perfil

Escopo: coluna `profiles.theme_preference` (migração `0003_preferencia_tema.sql`), sincronização da preferência entre navegador e perfil, e políticas RLS da tabela `profiles`.

Este documento separa o que foi testado, onde, e o que ainda depende de um projeto Supabase de desenvolvimento e de testes no navegador com login. Nenhum item abaixo está homologado no Supabase.

## 1. Classificação dos testes

| Categoria | O que cobre | Ambiente real usado | Estado |
|---|---|---|---|
| Unitários com repositório falso | Decisão ao autenticar, sincronização, falha de rede, pendência, isolamento por identificador (14 testes em `src/ui/tema/sincronizacao.test.ts`) | Vitest, em memória, sem rede nem banco | Executado: 14 aprovados |
| Unitários de tema (não são de integração) | Valores do CSS iguais aos do TypeScript, contraste WCAG, ausência de cores fixas nos componentes, script inicial (43 testes) | Vitest, sem navegador | Executado: 43 aprovados |
| Testes SQL do esquema | Migrações 0001 a 0003 e suíte completa (`supabase/testes/executar.sh`) | PostgreSQL 16 local, sem Supabase | Executado: 91 aprovados, 0 falhas |
| Testes de políticas RLS | 11 casos de permissão em `05_preferencia_tema.sql`, usando `set local role authenticated` e uma sessão simulada | PostgreSQL 16 local. O `auth.uid()` é um stub (`00_stub_supabase.sql`), não o JWT real do Supabase | Executado: aprovados. **Não validado com o Supabase Auth real** |
| Integração com Supabase real | Login, RLS com JWT real, gravação pelo cliente do navegador, chave anônima | Projeto Supabase de desenvolvimento | **Não executado**: não há projeto nem credenciais |
| Interface no navegador (visitante) | Alternância, persistência em `localStorage`, sem flash, teclado, sistema claro e escuro (16 casos, desktop e celular) | Chrome local com `next start`, sem Supabase | Executado: 16 aprovados |
| Interface no navegador (autenticado) | Fluxos da lista da seção 3 | Navegador com sessão real | **Não executado**: depende do Supabase de desenvolvimento e de uma tela de login, que ainda não existe |

Os 14 testes unitários de sincronização usam um repositório falso. Eles mostram a lógica de decisão, mas não provam que o cliente do Supabase se comporta como esperado. Não devem ser citados como integração.

## 2. Análise das políticas RLS de `profiles`

Políticas existentes (migração 0001, sem alteração):

- `perfil_leitura` (SELECT): `id = auth.uid()` ou `public.tem_papel('administrador')`. Administradores leem o perfil, e portanto a preferência, de qualquer usuário. Esse comportamento é intencional nesta versão, conforme decisão de manter a política.
- `perfil_atualizacao_dono` (UPDATE): `using (id = auth.uid())` e `with check (id = auth.uid())`. Só a linha do próprio usuário pode ser alterada, e a linha não pode ser movida para outro `id`.

Ausências, que bloqueiam por padrão com RLS ativa:

- Sem política de INSERT: usuários não criam perfis. Só o gatilho de `auth.users` cria. Coberto pelo teste "Aluno A não cria perfil para outro usuário".
- Sem política de DELETE: ninguém exclui perfis pela API. Coberto pelo teste "Aluno A não exclui o perfil do aluno B".
- Sem política de UPDATE para administradores: administradores não alteram a preferência de outros usuários. Coberto pelo teste "Administrador não altera preferência de aluno A".
- Visitante sem sessão: `auth.uid()` é nulo, então nenhuma linha passa em SELECT nem em UPDATE. Coberto pelos dois testes de visitante.

Grants: a migração de teste concede SELECT, INSERT, UPDATE e DELETE a `authenticated`, como o Supabase faz por padrão. Quem decide o acesso é a RLS, não o grant. Os testes confirmam o efeito das políticas com esses grants ativos.

Ponto de atenção: a política de UPDATE vale para todas as colunas da linha do próprio usuário, não só para `theme_preference`. Isso é o comportamento atual e não foi alterado. Um usuário pode, pela API, alterar o próprio `nome_exibicao`, o que já era permitido antes desta migração.

Nenhuma política foi substituída, removida ou ampliada.

## 3. Lista de verificação de homologação no Supabase de desenvolvimento

Executar somente depois que o projeto de desenvolvimento estiver conectado, com autorização explícita registrada. Nunca em produção.

Pré-condições:

- Projeto Supabase de desenvolvimento criado e identificado no ambiente (`NEXT_PUBLIC_SUPABASE_URL` e chaves configuradas fora do repositório).
- Migrações 0001, 0002 e 0003 aplicadas nessa ordem (`docs/homologacao-supabase.md` descreve o procedimento).
- Ao menos dois usuários de teste (aluno A e aluno B) e um administrador de teste, criados no próprio Supabase, sem senhas gravadas no repositório.
- Uma tela de login no navegador. Hoje o projeto não tem essa tela, então a homologação depende de sua criação ou de um procedimento manual equivalente.

Itens:

| # | Caso | Passos | Resultado esperado | Evidência a registrar | Estado |
|---|---|---|---|---|---|
| 1 | Login com usuário aluno | Entrar como aluno A | Sessão criada, sem erro | Captura ou log sem tokens | Não executado |
| 2 | Carregamento da preferência salva | Com `theme_preference = 'dark'` no perfil de A, entrar em navegador limpo | Tema escuro aplicado após a sincronização | Captura e valor lido do perfil | Não executado |
| 3 | Alteração do tema | Autenticado, escolher Claro | `profiles.theme_preference` vira `light` | Consulta ao perfil antes e depois | Não executado |
| 4 | Persistência após recarregar | Recarregar a página após o item 3 | Claro continua aplicado, sem voltar ao valor anterior | Captura após recarregar | Não executado |
| 5 | Logout e preservação da preferência local | Sair da sessão | Tema continua o último escolhido; nenhuma escrita no banco | Captura e consulta ao perfil (valor inalterado) | Não executado |
| 6 | Login em outro navegador ou dispositivo | Entrar como A em outro navegador, sem preferência local | Tema vem do perfil (`light`) | Captura do segundo navegador | Não executado |
| 7 | Sincronização da preferência | Alterar em um navegador e recarregar o outro | Segundo navegador adota o valor do perfil após recarregar | Duas capturas e a consulta ao perfil | Não executado |
| 8 | Tentativa de acesso à preferência de outro usuário | Autenticado como A, consultar e alterar o perfil de B pela API | Zero linhas em leitura e em alteração | Resposta da API sem dados de B | Coberto em PostgreSQL local, não no Supabase real |
| 9 | Leitura administrativa conforme a política existente | Autenticado como administrador, ler o perfil de A | Leitura permitida; alteração bloqueada | Resposta da API e tentativa de alteração sem efeito | Coberto em PostgreSQL local, não no Supabase real |

Critério de aprovação: todos os itens com resultado esperado confirmado e evidência anexada. Qualquer divergência vira entrada em `docs/lacunas-e-riscos.md`, e não é corrigida silenciosamente nem registrada como aprovada.

## 4. Registro de resultados

Os resultados desta homologação serão gravados em `docs/homologacao-preferencia-tema-resultados.md` no dia da execução, com data, projeto usado (identificador não sensível), versão do repositório e as evidências. Até lá, nenhum item acima está aprovado.

## 5. Limitações conhecidas

- A RLS foi testada no PostgreSQL local com um stub de `auth.uid()`. Isso confirma as regras das políticas, mas não o JWT, o papel `anon` real nem o comportamento do Supabase Auth.
- Os fluxos autenticados não foram testados no navegador.
- Firefox e Safari não foram testados.
- A política `perfil_leitura` permite leitura administrativa de todas as preferências. Se for necessário restringir, exige uma nova política e aprovação, pois altera a RLS existente.
