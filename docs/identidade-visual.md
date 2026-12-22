# Identidade visual da DevLearning Academy

Data da implementação: 2026-12-22. Base: "Implementação da Identidade Visual", Paleta 2 (Grafite, Azul Elétrico e Violeta).

## 1. Paleta oficial (Paleta 2)

Valores recebidos na especificação. Nenhum valor foi inventado.

| Cor | Hex | Uso |
|---|---|---|
| Grafite 900 | `#171923` | Fundo escuro; texto no tema claro |
| Grafite 800 | `#202331` | Superfície no tema escuro |
| Grafite 700 | `#292D3E` | Superfície secundária no tema escuro |
| Neve 50 | `#F5F6FA` | Fundo claro; texto no tema escuro |
| Branco | `#FFFFFF` | Superfície no tema claro |
| Azul 600 | `#2867D9` | Azul principal, tema claro |
| Azul 300 | `#78A5FF` | Azul principal, tema escuro |
| Violeta 600 | `#7855E5` | Recursos de IA, tema claro |
| Violeta 300 | `#B9A5FF` | Recursos de IA, tema escuro |

## 2. Tokens

Fonte única: `src/ui/tema/tokens.ts`. Os valores são repetidos em `src/app/globals.css` como variáveis `--cor-*`. Um teste (`tema.test.ts`) falha se os dois divergirem.

| Token | Claro | Escuro | Origem |
|---|---|---|---|
| fundo | Neve 50 | Grafite 900 | Especificação |
| superficie | Branco | Grafite 800 | Especificação |
| superficieSecundaria | Neve 50 | Grafite 700 | Escuro: especificação. Claro: **derivado**, a especificação não define |
| textoPrincipal | Grafite 900 | Neve 50 | Especificação |
| acaoPrincipal | Azul 600 | Azul 300 | Especificação |
| recursoIA | Violeta 600 | Violeta 300 | Especificação |
| foco | Azul 600 | Azul 300 | **Derivado**: a especificação pede foco visível, sem cor definida |
| borda | `rgb(23 25 35 / 0.14)` | `rgb(245 246 250 / 0.18)` | **Provisório**: opacidade do texto principal |

Tipografia, espaçamento, raio e sombra existem como grupos em `tokens.ts`, mas com valores **provisórios** (escala de 4px, raios de 6/8/12 px, sombra leve). A especificação pede esses grupos sem trazer valores.

Estados semânticos (valores recebidos na especificação de continuidade, sem alteração):

| Estado | Claro | Escuro | Fundo suave (claro / escuro) |
|---|---|---|---|
| Sucesso | `#087A59` | `#55D6A9` | `rgb(8 122 89 / 0.08)` / `/ 0.16` |
| Alerta | `#9A5B08` | `#F0BD68` | `rgb(154 91 8 / 0.08)` / `/ 0.16` |
| Erro | `#A72F2F` | `#FF8585` | `rgb(167 47 47 / 0.08)` / `/ 0.16` |
| Informação | `#2867D9` | `#78A5FF` | `rgb(40 103 217 / 0.08)` / `/ 0.16` |
| Foco | `#4385F5` | `#91B5FF` | (sem fundo suave) |

Os fundos suaves são **derivados**: a especificação pede fundo suave, mas não dá o valor. A opacidade do tema claro foi reduzida de 0,12 para 0,08 porque o texto de informação sobre 0,12 ficou em 4,42:1, abaixo de 4,5:1. Os testes verificam o contraste sobre o fundo composto.

O foco do tema claro e do escuro foi alinhado aos valores de estado de foco da especificação (antes usava a cor de ação principal).

Ainda **pendentes**: estados de interação além destes (hover, ativo, desabilitado), porque a especificação não define valores para eles.

## 3. Regras de aplicação

- Componentes usam classes de token (`bg-superficie`, `text-texto-principal`, `bg-acao-principal`, `text-recurso-ia`, `border-borda`, `outline-foco`). Nenhum componente em `src/app` ou `src/ui` contém hexadecimal ou cor arbitrária do Tailwind. Um teste verifica isso.
- Azul para ação principal, violeta para recursos de IA. Nenhum elemento usa as duas ao mesmo tempo.
- Estados não dependem só de cor: o botão selecionado tem `aria-pressed`, borda e peso de texto diferentes.
- Foco visível com contorno de 2 px na cor de foco.
- Transições de cor são desligadas com `prefers-reduced-motion` (`motion-reduce:transition-none`).

## 4. Alternância de aparência

Três opções: Claro, Escuro e Automático.

- **Visitantes**: a preferência fica em `localStorage`, na chave `devlearning-tema`. Valor inválido ou armazenamento bloqueado vira Automático.
- **Automático**: segue `prefers-color-scheme`, e reage a mudanças do sistema sem recarregar a página.
- **Sem flash**: um script inline no `<head>` aplica `data-tema` antes da primeira pintura. `suppressHydrationWarning` no `<html>` evita o aviso de hidratação causado por esse atributo.
- **Hidratação**: o estado React é lido do armazenamento depois que a página monta. Só então o tema é aplicado pelo provedor (`ProvedorTema`).
- **Teclado**: os botões são nativos (Tab, Enter, Espaço).
- **Estado anunciado**: `aria-pressed` em cada botão, texto "(selecionado)" para leitores de tela e região `aria-live` com o tema em uso.

### 4.1 Preferência persistida no perfil

Código: `src/ui/tema/sincronizacao.ts` (regras puras e orquestração), `src/infra/supabase/preferencia-tema.ts` (repositório Supabase), `src/ui/tema/ProvedorTema.tsx` (integração). Banco: migração `supabase/migrations/0003_preferencia_tema.sql`.

Valores no banco: `light`, `dark`, `system`. Na aplicação: `claro`, `escuro`, `automatico`. Padrão: `system`.

Fontes e precedência:

- **Visitante**: o `localStorage` é a única fonte.
- **Usuário autenticado**: `profiles.theme_preference` é a fonte de verdade. O `localStorage` guarda o último valor válido, para uso offline e antes da sessão carregar.
- **Mudança enquanto autenticado**: grava no navegador e no perfil. Se a gravação falhar, marca uma pendência (`devlearning-tema-pendente`) e reenvia ao recuperar a conexão.
- **Primeiro login sem preferência anterior**: `system` no banco não é escolha do usuário. Se houver escolha local explícita (claro ou escuro), ela é enviada ao perfil. Se não houver, o tema segue o sistema e nada é gravado.
- **Login com preferência gravada**: o valor do perfil prevalece sobre o local, salvo quando há pendência.
- **Logout**: a preferência local continua valendo. Nenhuma chamada ao banco é feita.
- **Falha de rede na leitura**: mantém o último valor local válido e marca o status como offline.
- **Valor remoto inválido**: tratado como ausente.

Segurança: a leitura e a escrita passam pelo cliente do navegador, com a sessão do próprio usuário. Quem garante o isolamento é a RLS da tabela `profiles`, não o código. A migração não altera políticas. Ela só acrescenta a coluna, com `check` e padrão `system`. Os testes em `supabase/testes/05_preferencia_tema.sql` verificam o `check`, a leitura e a escrita apenas no próprio perfil, a recusa a visitantes sem sessão e a leitura do administrador pela política `perfil_leitura` que já existia.

Não aplicada em produção. Não foi executada contra um projeto Supabase real: a validação foi feita só em PostgreSQL local. A análise das políticas e a lista de verificação estão em `docs/homologacao-preferencia-tema.md`.

## 5. Componentes verificados

| Componente | Arquivo | Situação |
|---|---|---|
| Provedor de tema | `src/ui/tema/ProvedorTema.tsx` | Verificado (testes de navegador e unitários) |
| Seletor de aparência | `src/ui/tema/SeletorTema.tsx` | Verificado nos dois viewports |
| Página inicial (exemplo de superfície, botão, selo de IA) | `src/app/page.tsx` | Verificada visualmente nos dois temas |
| Script inicial anti-flash | `src/ui/tema/logica.ts` | Executado em teste com contexto simulado |

Componentes citados na especificação que **ainda não existem** no projeto: Sidebar, Topbar, Dashboard, Cards, Modais, Menus, Tabelas, Indicadores de progresso, Mapa de competências, Editor de código, Console e Área do tutor. Não foram criados nesta etapa. Quando existirem, precisam consumir os mesmos tokens e passar pelos mesmos testes.

## 6. Testes executados

- Unitários: 80 aprovados (`npm test`), em 4 arquivos: 9 de ambiente, 14 do adaptador OpenAI, 43 do tema (`tema.test.ts`: valores do CSS iguais aos do TypeScript, contraste WCAG nos pares usados e nos estados sobre fundo suave, nenhum hexadecimal em componentes, lógica de preferência e script inicial com armazenamento normal, adulterado e bloqueado) e 14 da sincronização (`sincronizacao.test.ts`, com repositório falso).
- Sincronização: login com preferência gravada, primeiro login, mudança autenticada, logout, falha de rede na leitura e na gravação, reenvio da pendência, valor remoto inválido, isolamento entre usuários (cada chamada usa o identificador do próprio usuário) e a regra de decisão ao autenticar.
- SQL (`supabase/testes/executar.sh`, PostgreSQL 16 local): 91 aprovados, 0 falhas. Os 16 da preferência de tema estão em `05_preferencia_tema.sql`, sendo 11 casos de RLS e permissão. São testes locais com stub de `auth.uid()`, não testes contra o Supabase Auth real.
- Detalhamento por categoria, análise das políticas e lista de verificação de homologação: `docs/homologacao-preferencia-tema.md`.
- Não executado: fluxos autenticados no navegador contra Supabase real. Não há projeto de desenvolvimento nem credenciais. Os fluxos autenticados estão cobertos pelos testes unitários e pelos SQL, não por teste de navegador.
- Contraste: todos os pares de texto testados passam em 4,5:1, e os de foco em 3:1, nos dois temas. Os valores vêm da especificação, sem alteração.
- Navegador (Playwright com Chrome do sistema): 16 aprovados, 8 por viewport (desktop 1280 px e celular 390 px). Cobrem: inicialização em claro e escuro, preferência automática, persistência após recarregar, mudança do sistema sem recarregar, aplicação antes da hidratação, teclado, preservação do conteúdo ao trocar de tema e captura de evidência.
- Build com valores de teste: passa.

Problemas encontrados e corrigidos durante os testes:

1. `color-scheme` recebia `"escuro"`, valor inválido em CSS. Corrigido para `dark` e `light`.
2. Race no provedor: o primeiro render sobrescrevia o tema aplicado pelo script inicial, causando flash. Corrigido com a flag `lido`.
3. O texto do botão ativo usava `text-white`, cor fixa que perdia contraste no tema escuro. Trocado por `text-fundo`.

## 7. Evidências visuais

Arquivos em `docs/evidencias/`:

- `tema-claro-desktop.png` e `tema-escuro-desktop.png` (1280 × 800)
- `tema-claro-celular.png` e `tema-escuro-celular.png` (390 × 844)

## 8. Limitações

- Estados de interação além de sucesso, alerta, erro, informação e foco (hover, ativo, desabilitado): pendentes.
- Superfície secundária do tema claro, borda, fundos suaves e grupos de tipografia, espaçamento, raio e sombra: derivados ou provisórios, marcados em `tokens.ts`.
- Persistência no perfil: implementada no código e na migração 0003, testada localmente. Não aplicada em produção e não validada contra Supabase real. O login ainda não tem interface, então o fluxo autenticado não foi exercitado no navegador. Os fluxos autenticados não estão homologados.
- A política `perfil_leitura` permite que administradores leiam a preferência de qualquer usuário. Mantida conforme a política existente, sem alteração. Administradores não alteram a preferência de outros usuários.
- Componentes listados na especificação, como editor de código, console e área do tutor: não existem ainda. A aparência escura fixa do editor não pode ser verificada.
- Os testes de navegador rodam sobre `next start` em Chrome do sistema. Não foram testados em Firefox nem Safari.
