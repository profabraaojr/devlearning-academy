// Tokens visuais da DevLearning Academy. Fonte única de valores.
//
// Paleta 2: Grafite, Azul Elétrico e Violeta (especificação "Implementação da
// Identidade Visual"). Estados semânticos: especificação "Continuidade da Identidade
// Visual e Preparação da Subetapa 1B", seção 1.
//
// Componentes consomem os tokens via classes Tailwind (bg-superficie, text-texto-principal,
// text-sucesso, bg-alerta-suave...), nunca valores hexadecimais.
//
// Valores provisórios (tipografia, espaçamento, raios, sombras, superfície secundária
// do tema claro e bordas) estão marcados. Ver docs/identidade-visual.md.

// ---------- Paleta primitiva ----------
export const paletaPrimitiva = {
  grafite900: "#171923",
  grafite800: "#202331",
  grafite700: "#292D3E",
  neve50: "#F5F6FA",
  branco: "#FFFFFF",
  azul600: "#2867D9",
  azul300: "#78A5FF",
  violeta600: "#7855E5",
  violeta300: "#B9A5FF",
} as const;

// ---------- Estados semânticos ----------
// Valores aprovados na especificação de continuidade (seção 1).
export const estadosClaro = {
  sucesso: "#087A59",
  alerta: "#9A5B08",
  erro: "#A72F2F",
  informacao: "#2867D9",
  foco: "#4385F5",
} as const;

export const estadosEscuro = {
  sucesso: "#55D6A9",
  alerta: "#F0BD68",
  erro: "#FF8585",
  informacao: "#78A5FF",
  foco: "#91B5FF",
} as const;

// Fundos suaves: DERIVADOS. A especificação pede "fundos suaves correspondentes"
// sem valores. Cada um é a cor do estado com opacidade, aplicada sobre a superfície.
export const fundosSuaves = {
  claro: {
    sucesso: "rgb(8 122 89 / 0.08)",
    alerta: "rgb(154 91 8 / 0.08)",
    erro: "rgb(167 47 47 / 0.08)",
    informacao: "rgb(40 103 217 / 0.08)",
  },
  escuro: {
    sucesso: "rgb(85 214 169 / 0.16)",
    alerta: "rgb(240 189 104 / 0.16)",
    erro: "rgb(255 133 133 / 0.16)",
    informacao: "rgb(120 165 255 / 0.16)",
  },
} as const;

// ---------- Temas ----------
export const temaClaro = {
  fundo: paletaPrimitiva.neve50,
  superficie: paletaPrimitiva.branco,
  // PROVISÓRIO: a especificação não define superfície secundária no tema claro.
  superficieSecundaria: paletaPrimitiva.neve50,
  textoPrincipal: paletaPrimitiva.grafite900,
  acaoPrincipal: paletaPrimitiva.azul600,
  recursoIA: paletaPrimitiva.violeta600,
  foco: estadosClaro.foco,
  // PROVISÓRIO: borda sem valor na especificação. Texto com 14% de opacidade.
  borda: "rgb(23 25 35 / 0.14)",
  sucesso: estadosClaro.sucesso,
  alerta: estadosClaro.alerta,
  erro: estadosClaro.erro,
  informacao: estadosClaro.informacao,
} as const;

export const temaEscuro = {
  fundo: paletaPrimitiva.grafite900,
  superficie: paletaPrimitiva.grafite800,
  superficieSecundaria: paletaPrimitiva.grafite700,
  textoPrincipal: paletaPrimitiva.neve50,
  acaoPrincipal: paletaPrimitiva.azul300,
  recursoIA: paletaPrimitiva.violeta300,
  foco: estadosEscuro.foco,
  // PROVISÓRIO: borda sem valor na especificação. Texto com 18% de opacidade.
  borda: "rgb(245 246 250 / 0.18)",
  sucesso: estadosEscuro.sucesso,
  alerta: estadosEscuro.alerta,
  erro: estadosEscuro.erro,
  informacao: estadosEscuro.informacao,
} as const;

// ---------- Tipografia, espaçamento, raio e sombra (PROVISÓRIOS) ----------
// Aprovados provisoriamente pela equipe; podem ser refinados após as telas.
export const tipografia = {
  fonteSans: "ui-sans-serif, system-ui, -apple-system, \"Segoe UI\", Roboto, Arial, sans-serif",
  fonteMono: "ui-monospace, SFMono-Regular, Menlo, Consolas, monospace",
} as const;

export const espacamento = {
  base: "0.25rem",
} as const;

export const raio = {
  pequeno: "0.375rem",
  medio: "0.5rem",
  grande: "0.75rem",
} as const;

export const sombra = {
  suave: "0 1px 2px rgb(0 0 0 / 0.08)",
} as const;

// ---------- Tipos ----------
export type TemaNome = "claro" | "escuro";
export type PreferenciaTema = TemaNome | "automatico";
export type NomeCor = keyof typeof temaClaro;
export type TokensTema = Record<NomeCor, string>;
export type NomeEstado = keyof typeof estadosClaro;

export const origemPaleta = "paleta-2" as const;
