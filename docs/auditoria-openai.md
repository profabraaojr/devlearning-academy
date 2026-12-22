# Auditoria da integração OpenAI Responses API (Pendência 01)

Data da verificação: 2026-12-22

## Versão do SDK

- Pacote: `openai`, versão fixada exatamente em `7.80.0` no `package.json`.
- Verificação: versão instalada conferida no `node_modules` e tipos lidos a partir dela.

## Documentação consultada

- Referência Responses API e guia de início rápido da OpenAI.
- Limitação: as páginas `platform.openai.com` não puderam ser abertas por WebFetch (domínio fora da lista permitida neste ambiente). Os parâmetros foram verificados por trechos de busca em `developers.openai.com` e pelos tipos do SDK 7.80.0 instalado. A conferência direta com a página oficial continua pendente.

## Parâmetros usados

- `model`: lido da variável de ambiente `AI_MODEL`. Nenhum modelo foi escolhido nem fixado no código. A escolha é do responsável pelo ambiente.
- `instructions`: instrução do sistema da funcionalidade.
- `input`: texto montado com contexto da aula e arquivos tratados como dados delimitados.
- `max_output_tokens`: padrão 1024.
- `store`: `false`.
- `safety_identifier`: SHA-256 do identificador interno do usuário, sem enviar o identificador bruto.
- `text.format`: `json_schema` com `strict: true` para saída estruturada.

Observação verificada: `output_text` não é preenchido por `responses.create`. O adaptador extrai o texto do array `output[].content[].output_text`.

## Erros tratados

Mapeamento das classes do SDK para códigos internos: autenticação, permissão, limite de taxa, timeout, conexão indisponível, erro interno, requisição inválida, entidade não processável, não encontrado e erro genérico. Saída incompleta, erro retornado pelo fornecedor e JSON inválido ou fora do esquema também são tratados.

## Controles

- Limite de caracteres de entrada: 20000.
- Timeout padrão: 30000 ms.
- Limite diário de uso por usuário, verificado antes da chamada.
- Registro de consumo em sucesso e em falha. Falha ao registrar o consumo interrompe a operação (fail-closed).
- Chave de API nunca registrada em log.

## Testes

- Arquivo: `src/infra/ia/openai-responses.test.ts`.
- 14 testes com `fetch` simulado, serialização real do SDK. Cobrem: resposta válida, contextualização de aula, análise de código, identificação de erro, resposta estruturada, falha de autenticação, limite de uso, indisponibilidade do fornecedor, entre outros.
- Resultado: 14/14 aprovados.

## Limitações e pendências

- Nenhuma chamada real à API foi feita. Não há chave disponível, e nenhuma foi inventada.
- O modelo ainda não foi verificado ao vivo. A compatibilidade do modelo escolhido precisa ser conferida com uma chave real.
- Teste de integração contra a API real depende de credencial por ambiente (desenvolvimento e produção).
