# Plataforma de ensino de tecnologia e programação

Plataforma educacional gratuita para programação, desenvolvimento web e inteligência artificial, com trilhas de aprendizagem, ambiente de programação integrado, fluxo editorial com aprovação pedagógica, matriz de competências e tutor de IA.

**Situação atual:** documentação, modelo de dados e migrações 0001, 0002 e 0003 implementados e testados localmente (91 testes SQL aprovados em PostgreSQL 16). Adaptador OpenAI implementado e testado com resposta simulada. LiveCodes homologado para seis linguagens no site público; SQL não habilitado. Nada foi homologado no Supabase ainda. Subetapa 1A: aplicação, validação de ambiente, clientes do Supabase e build verificados; identidade visual Paleta 2 com tema claro, escuro e automático (80 testes unitários e 16 de navegador aprovados). Preferência de tema no perfil (migração 0003, sincronização e testes locais) implementada, não aplicada em produção e não validada contra Supabase real. Os fluxos autenticados não foram homologados no navegador: a lista de verificação está em `docs/homologacao-preferencia-tema.md`. Pendências do tema em `docs/identidade-visual.md`. Ver `docs/planejamento.md`, seção 4, e `docs/lacunas-e-riscos.md`, seção 6.

## Documentação

| Documento | Conteúdo |
| --- | --- |
| `docs/arquitetura.md` | Ambientes, camadas, interfaces de integração, fluxos, segurança e estrutura de pastas |
| `docs/decisoes.md` | Registro de decisões técnicas e oficiais (ADR-001 a ADR-013) |
| `docs/modelo-de-dados.md` | Entidades, decisões de modelagem e pendências do esquema |
| `docs/permissoes.md` | Papéis, diagramas de estado do fluxo editorial e das avaliações, matriz de permissões |
| `docs/planejamento.md` | Matriz de decisões, etapas, subetapas e critérios de aceitação |
| `docs/lacunas-e-riscos.md` | Situação das questões abertas, garantias do banco, dependências externas, riscos e estado de verificação |
| `docs/migracao-entrega-competencias.sql` | Cópia idêntica da migração 0002 (a fonte oficial é `supabase/migrations/`) |
| `docs/auditoria-openai.md` | Verificação do adaptador OpenAI: SDK, parâmetros, testes e limitações |
| `docs/homologacao-livecodes.md` | Matriz de linguagens do LiveCodes com resultados de execução |
| `docs/diagnostico-saida-sql.md` | Investigação da saída SQL não visível no LiveCodes |
| `docs/homologacao-supabase.md` | Procedimento para homologar no Supabase de desenvolvimento (não executado) |
| `docs/identidade-visual.md` | Paleta 2, tokens, regras de aplicação, alternância de tema, testes e limitações |
| `docs/homologacao-preferencia-tema.md` | Classificação dos testes da preferência de tema, análise RLS de `profiles` e lista de verificação para o Supabase de desenvolvimento |

## Banco de dados

```
supabase/
├── migrations/
│   ├── 0001_schema_inicial.sql     esquema, gatilhos e políticas RLS
│   ├── 0002_entrega_competencias.sql   entregas por competência, auditoria e bloqueio de exclusão
│   └── 0003_preferencia_tema.sql       coluna theme_preference em profiles (light, dark, system)
└── testes/
    ├── 00_stub_supabase.sql         simulação mínima do Supabase (apenas para teste local)
    ├── 01_helpers.sql               função de teste por papel de usuário
    ├── 02_dados_e_testes.sql        casos de teste do esquema
    ├── 03_grants.sql                permissões equivalentes ao padrão do Supabase
    ├── 04_entregas.sql              casos de teste de entregas por competência
    ├── 05_preferencia_tema.sql      casos de teste da preferência de tema no perfil
    ├── verificar_estado.sql         relatório de migrações, tabelas, RLS, políticas e gatilhos (somente leitura)
    └── executar.sh                  executa tudo em PostgreSQL local e mostra PASS e FALHA
```

Executar a suíte em um PostgreSQL local (testado com PostgreSQL 16). Resultado de 2026-12-21: 91 PASS, 0 FALHA:

```bash
sudo -u postgres bash supabase/testes/executar.sh
```

Relatório de estado do banco de teste:

```bash
sudo -u postgres psql -d devlearning_teste -f supabase/testes/verificar_estado.sql
```

A suíte usa um esquema `auth` simulado. Ela não substitui o teste no projeto Supabase de desenvolvimento, que ainda precisa ser feito após a aplicação da migração.

Aplicar a migração em um projeto Supabase, depois de criá-lo:

```bash
supabase link --project-ref <ref-do-projeto-de-desenvolvimento>
supabase db push
```

O primeiro administrador precisa ser inserido manualmente, com a chave de serviço, em `user_roles`.

## Configuração

Ambientes de desenvolvimento e produção usam chaves diferentes. Nenhuma chave é versionada. As variáveis abaixo serão lidas a partir da Subetapa 1A.

| Variável | Exposição | Ambientes |
| --- | --- | --- |
| `NEXT_PUBLIC_SUPABASE_URL` | Pública | Dev e prod, valores distintos |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | Pública, protegida por RLS | Dev e prod, valores distintos |
| `SUPABASE_SERVICE_ROLE_KEY` | Somente servidor | Dev e prod, valores distintos |
| `OPENAI_API_KEY` | Somente servidor | Dev e prod, valores distintos |
| `AI_MODEL` | Somente servidor | Dev e prod |
| `LIVECODES_APP_URL` | Pública | Dev e prod |

Os valores são colocados diretamente no ambiente de cada provedor, ou em `.env.local` na máquina de desenvolvimento. Não devem ser enviados por chat nem commitados. O arquivo `.env.example` lista os nomes, sem valores. Procedimento de homologação no Supabase: `docs/homologacao-supabase.md`.

## Estrutura do repositório

```
devlearning/
├── README.md
├── docs/
├── supabase/
│   ├── migrations/
│   └── testes/
└── (Subetapa 1A em diante)
    ├── src/
    │   ├── app/
    │   ├── modules/
    │   ├── infra/
    │   └── ui/
    ├── content/
    └── tests/
```
