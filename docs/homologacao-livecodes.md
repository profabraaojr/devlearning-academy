# Homologação LiveCodes (Pendência 02)

Data da verificação: 2026-12-22
Método: execução real no app público https://livecodes.io, em navegador cloud (Chromium headless), usando os parâmetros de URL (`lang`, `<linguagem>=<código>`, `tools=console`, `activeEditor=script`). Cada caso foi observado no painel de console e/ou no painel de resultado.

Limitações do método: o teste não usou uma instância self-hosted nem o ambiente de desenvolvimento do projeto. Os resultados valem para o livecodes.io público e precisam ser repetidos na instância que o projeto adotar.

## Critérios de estado

- Homologada: edição, execução no navegador (ou no runtime declarado) e captura de erro comprovadas.
- Homologada com limitações: execução comprovada, com limitação registrada.
- Não homologada: execução não comprovada.
- Apenas edição disponível: o editor funciona, mas a execução não foi comprovada.

Homologação documental não basta. Nenhuma linguagem entra no ambiente do estudante sem execução comprovada aqui.

## Matriz

| Linguagem | Edição/highlight | Execução de sucesso | Captura de erro | Resultado visível | Estado |
|---|---|---|---|---|---|
| JavaScript | Sim | Sim: `LC_JS_OK 42` no console | Sim: `Error: Uncaught Error: LC_JS_EXC` | Console | Homologada |
| HTML | Sim | Sim: parágrafo "Teste" renderizado; console `LC_HTML_OK` | Sim: `LC_HTML_EXC` no console | Painel de resultado e console | Homologada |
| CSS | Sim | Sim: estilo aplicado; console `LC_CSS_OK rgb(255, 0, 0)` (cor computada confirma o CSS) | Erro de runtime com CSS presente: `LC_CSS_EXC` capturado | Painel de resultado | Homologada com limitações |
| TypeScript | Sim | Sim: `LC_TS_OK 42` | Sim: `LC_TS_EXC` no console | Console | Homologada com limitações |
| React (JSX) | Sim | Sim: h1 "Olá" renderizado; console `LC_JSX_OK` | Sim: `LC_JSX_EXC` no console | Painel de resultado e console | Homologada |
| Python | Sim | Sim: `LC_PY_OK` no console (Pyodide carregou) | Sim: traceback `ValueError: LC_PY_EXC` no console | Console | Homologada com limitações |
| SQL | Sim | Não comprovada: sem saída visível no console nem no painel de resultado, nos casos de sucesso e de erro | Não comprovada | Nenhum | Apenas edição disponível |

## Limitações registradas

- TypeScript: é apenas transpilação. O teste `const s: string = 1;` executou e imprimiu `1`, sem diagnóstico de tipo. Não há verificação de tipos nesse fluxo.
- CSS: erros de sintaxe CSS são silenciosos no navegador. Só foi testado erro de runtime em JavaScript com CSS presente.
- Python: a primeira carga do runtime (Pyodide) é lenta. O teste aguardou até cerca de 3 minutos em alguns casos.
- SQL: a execução não produziu saída visível, nem pela URL nem com execução explícita pelo botão Run (testado em 2026-12-22). O PostgreSQL local retorna os mesmos resultados normalmente, então o problema não está no banco. A causa não foi identificada. Ver `docs/diagnostico-saida-sql.md`. Até a causa ser resolvida, SQL não é habilitado no ambiente do estudante.
- Reinicialização: o teste de reinicialização (recarregar a mesma URL e confirmar o token) foi feito de forma implícita em vários casos, mas não foi registrado como etapa separada para cada linguagem. Não deve ser considerado comprovado para todas.

## Decisão operacional

- Habilitar no ambiente do estudante: JavaScript, HTML, CSS, TypeScript, React e Python, respeitadas as limitações acima.
- Não habilitar: SQL, até nova homologação com saída visível.

## O que ainda depende de ação externa

- Escolha da instância LiveCodes (público, self-hosted ou Docker) pelo projeto.
- Repetir a matriz na instância escolhida.
- Verificar a causa do silêncio do SQL com DevTools em sessão real, e registrar nova evidência.
