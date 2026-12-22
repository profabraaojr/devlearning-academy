# Diagnóstico: saída SQL não visível

Data: 2026-12-22

## Problema

No LiveCodes (https://livecodes.io), o modo SQL não mostrou saída visível, nem no console nem no painel de resultado, em nenhum dos casos: `select 'LC_SQL_OK' as msg;`, `create/insert/select` e erro `select * from tabela_inexistente;`. As outras linguagens mostraram saída normalmente.

## O que foi verificado

| Hipótese | Teste | Resultado |
|---|---|---|
| O PostgreSQL local não retorna resultado | `psql` com `select 'LC_SQL_OK' ... from controle_sql` | Confirmado que retorna: `LC_SQL_OK | 2`. Erro de tabela inexistente também aparece, em stderr |
| A suíte de testes depende de SELECT para registrar resultado | Leitura de `executar.sh` | Não depende. Os resultados vêm de `RAISE NOTICE`, filtrados por `grep NOTICE` |
| O SQL do LiveCodes não executou automaticamente pela URL | Execução explícita com botão Run após carregar | Não confirmado: o Run também não mostrou saída |
| A execução automática pela URL falhou em outras linguagens | Mesma técnica em JavaScript, Python e outras | Não: nelas a saída apareceu sem ação manual |
| Mensagens em `RAISE NOTICE` ou `client_min_messages` escondem saída | Busca em `supabase/` | Não há `set client_min_messages` nem `ON_ERROR` que oculte saída de SELECT |
| Transação não confirmada oculta resultado | Revisão dos scripts | Não há `BEGIN` nos scripts de teste. Cada `psql -f` roda em modo autocommit |

## Conclusões

1. O problema não está no PostgreSQL nem nas migrações. O banco local retorna resultados de SELECT e erros normalmente.
2. Os scripts de teste não produzem saída de SELECT, mas isso é esperado: o runner registra apenas `NOTICE`. Não é a causa do problema no LiveCodes, porque o LiveCodes não usa esses scripts.
3. A causa do silêncio no LiveCodes não foi identificada. Não há evidência para atribuí-la ao runtime SQL do LiveCodes, ao carregamento de WebAssembly, ao painel de resultado ou ao navegador cloud.

## Hipóteses ainda não confirmadas

- O runtime SQL do LiveCodes não carrega no navegador cloud (por exemplo, WebAssembly bloqueado ou falha de carregamento sem erro visível).
- O painel de resultado do SQL usa um iframe que o navegador cloud não consegue renderizar para captura. Não há como confirmar, porque o snapshot mostra o frame como "[frame not read]".
- Uma configuração padrão do LiveCodes para SQL exige um backend ou um banco configurado, que não existe na URL usada.

Para confirmar qualquer uma delas, é preciso um dos seguintes: o console do navegador (DevTools) na sessão real, ou a instância do LiveCodes em ambiente próprio com logs acessíveis.

## Decisão

- SQL permanece como "Apenas edição disponível" na matriz. Não é habilitado no ambiente do estudante.
- Nenhum comando SQL funcional foi alterado para produzir mensagens visuais.
- O banco de dados real é verificado por `supabase/testes/verificar_estado.sql` e pela suíte, não pelo LiveCodes.

## Próximo passo sugerido

Abrir o livecodes.io em um navegador com DevTools, executar o caso SQL e registrar o erro do console. Se o erro for de carregamento de WebAssembly, a causa fica confirmada. Só então decidir se SQL será homologado ou se o caminho é outro.
