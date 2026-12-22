import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import vm from "node:vm";
import { describe, expect, it } from "vitest";
import { CHAVE_PREFERENCIA, SCRIPT_TEMA_INICIAL, ehPreferencia, gravarPreferencia, lerPreferencia, resolverTema } from "./logica";
import { temaClaro, temaEscuro, paletaPrimitiva, fundosSuaves, estadosClaro, estadosEscuro } from "./tokens";

const RAIZ = join(__dirname, "..", "..", "..");

function lerCss(): string {
  return readFileSync(join(RAIZ, "src", "app", "globals.css"), "utf8");
}

// Extrai o bloco de variáveis de um seletor do CSS.
function variaveisDoBloco(css: string, seletor: string): Record<string, string> {
  const inicio = css.indexOf(`${seletor} {`);
  expect(inicio, `bloco ${seletor} ausente`).toBeGreaterThanOrEqual(0);
  const fim = css.indexOf("}", inicio);
  const corpo = css.slice(inicio, fim);
  const resultado: Record<string, string> = {};
  for (const linha of corpo.split("\n")) {
    const m = /^\s*(--cor-[a-z-]+):\s*(.+?);/.exec(linha);
    if (m) resultado[m[1]] = m[2];
  }
  return resultado;
}

const normalizar = (valor: string) => valor.toLowerCase().replace(/\s+/g, " ").trim();

const mapaCss: Record<keyof typeof temaClaro, string> = {
  fundo: "--cor-fundo",
  superficie: "--cor-superficie",
  superficieSecundaria: "--cor-superficie-secundaria",
  textoPrincipal: "--cor-texto-principal",
  acaoPrincipal: "--cor-acao-principal",
  recursoIA: "--cor-recurso-ia",
  foco: "--cor-foco",
  borda: "--cor-borda",
  sucesso: "--cor-sucesso",
  alerta: "--cor-alerta",
  erro: "--cor-erro",
  informacao: "--cor-informacao",
};

const mapaSuaves: Record<"sucesso" | "alerta" | "erro" | "informacao", string> = {
  sucesso: "--cor-sucesso-suave",
  alerta: "--cor-alerta-suave",
  erro: "--cor-erro-suave",
  informacao: "--cor-informacao-suave",
};

it("fundos suaves do CSS são idênticos aos de tokens.ts", () => {
  const claro = variaveisDoBloco(lerCss(), ":root,\n[data-tema=\"claro\"]");
  const escuro = variaveisDoBloco(lerCss(), "[data-tema=\"escuro\"]");
  for (const [nome, variavel] of Object.entries(mapaSuaves)) {
    expect(normalizar(claro[variavel]), variavel).toBe(normalizar(fundosSuaves.claro[nome as keyof typeof fundosSuaves.claro]));
    expect(normalizar(escuro[variavel]), variavel).toBe(normalizar(fundosSuaves.escuro[nome as keyof typeof fundosSuaves.escuro]));
  }
});

it("estados semânticos conferem com a especificação de continuidade", () => {
  expect(estadosClaro).toEqual({ sucesso: "#087A59", alerta: "#9A5B08", erro: "#A72F2F", informacao: "#2867D9", foco: "#4385F5" });
  expect(estadosEscuro).toEqual({ sucesso: "#55D6A9", alerta: "#F0BD68", erro: "#FF8585", informacao: "#78A5FF", foco: "#91B5FF" });
});

describe("tokens e CSS", () => {
  it("valores do tema claro no CSS são idênticos aos de tokens.ts", () => {
    const css = variaveisDoBloco(lerCss(), ":root,\n[data-tema=\"claro\"]");
    for (const [nome, variavel] of Object.entries(mapaCss)) {
      expect(normalizar(css[variavel]), variavel).toBe(normalizar(temaClaro[nome as keyof typeof temaClaro]));
    }
  });

  it("valores do tema escuro no CSS são idênticos aos de tokens.ts", () => {
    const css = variaveisDoBloco(lerCss(), "[data-tema=\"escuro\"]");
    for (const [nome, variavel] of Object.entries(mapaCss)) {
      expect(normalizar(css[variavel]), variavel).toBe(normalizar(temaEscuro[nome as keyof typeof temaEscuro]));
    }
  });

  it("a paleta primitiva contém os valores oficiais da Paleta 2", () => {
    expect(paletaPrimitiva).toMatchObject({
      grafite900: "#171923",
      neve50: "#F5F6FA",
      branco: "#FFFFFF",
      azul600: "#2867D9",
      violeta600: "#7855E5",
      grafite800: "#202331",
      grafite700: "#292D3E",
      azul300: "#78A5FF",
      violeta300: "#B9A5FF",
    });
  });
});

// Mistura um rgb(r g b / a) sobre um hex de fundo, para medir o contraste real do fundo suave.
function sobrepor(rgba: string, fundoHex: string): string {
  const m = /rgb\((\d+) (\d+) (\d+) \/ ([\d.]+)\)/.exec(rgba);
  if (!m) throw new Error(`cor não suportada: ${rgba}`);
  const [r, g, b, a] = [Number(m[1]), Number(m[2]), Number(m[3]), Number(m[4])];
  const base = [1, 3, 5].map((i) => parseInt(fundoHex.slice(i, i + 2), 16));
  const mistura = [r, g, b].map((c, i) => Math.round(c * a + base[i] * (1 - a)));
  return "#" + mistura.map((c) => c.toString(16).padStart(2, "0")).join("").toUpperCase();
}

// Contraste WCAG 2.x
function luminancia(hex: string): number {
  const canais = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
  const [r, g, b] = canais.map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}
function contraste(a: string, b: string): number {
  const [claro, escuro] = [luminancia(a), luminancia(b)].sort((x, y) => y - x);
  return (claro + 0.05) / (escuro + 0.05);
}

describe("contraste", () => {
  const pares: [string, string, string, number][] = [
    ["claro", temaClaro.textoPrincipal, temaClaro.fundo, 4.5],
    ["claro", temaClaro.textoPrincipal, temaClaro.superficie, 4.5],
    ["claro", paletaPrimitiva.neve50, temaClaro.acaoPrincipal, 4.5],
    ["claro", temaClaro.recursoIA, temaClaro.superficie, 4.5],
    ["claro", temaClaro.foco, temaClaro.fundo, 3],
    ["escuro", temaEscuro.textoPrincipal, temaEscuro.fundo, 4.5],
    ["escuro", temaEscuro.textoPrincipal, temaEscuro.superficie, 4.5],
    ["escuro", temaEscuro.textoPrincipal, temaEscuro.superficieSecundaria, 4.5],
    ["escuro", paletaPrimitiva.grafite900, temaEscuro.acaoPrincipal, 4.5],
    ["escuro", temaEscuro.recursoIA, temaEscuro.superficie, 4.5],
    ["escuro", temaEscuro.foco, temaEscuro.fundo, 3],
  ];
  for (const [tema, texto, fundo, minimo] of pares) {
    it(`${tema}: ${texto} sobre ${fundo} >= ${minimo}:1`, () => {
      expect(contraste(texto, fundo)).toBeGreaterThanOrEqual(minimo);
    });
  }
});

function arquivosTsx(dir: string): string[] {
  return readdirSync(dir).flatMap((nome) => {
    const caminho = join(dir, nome);
    if (statSync(caminho).isDirectory()) return arquivosTsx(caminho);
    return nome.endsWith(".tsx") ? [caminho] : [];
  });
}

describe("contraste dos estados", () => {
  const casos: [string, string, string][] = [
    ["claro", estadosClaro.sucesso, temaClaro.superficie],
    ["claro", estadosClaro.alerta, temaClaro.superficie],
    ["claro", estadosClaro.erro, temaClaro.superficie],
    ["claro", estadosClaro.informacao, temaClaro.superficie],
    ["escuro", estadosEscuro.sucesso, temaEscuro.superficie],
    ["escuro", estadosEscuro.alerta, temaEscuro.superficie],
    ["escuro", estadosEscuro.erro, temaEscuro.superficie],
    ["escuro", estadosEscuro.informacao, temaEscuro.superficie],
  ];
  for (const [tema, cor, fundo] of casos) {
    it(`${tema}: texto ${cor} sobre superfície >= 4.5:1`, () => {
      expect(contraste(cor, fundo)).toBeGreaterThanOrEqual(4.5);
    });
  }
  const suaves: { tema: "claro" | "escuro"; nome: "sucesso" | "alerta" | "erro" | "informacao" }[] = [];
  for (const nome of ["sucesso", "alerta", "erro", "informacao"] as const) {
    suaves.push({ tema: "claro", nome });
    suaves.push({ tema: "escuro", nome });
  }
  for (const { tema, nome } of suaves) {
    it(`${tema}: texto de ${nome} sobre fundo suave >= 4.5:1`, () => {
      const base = tema === "claro" ? temaClaro.superficie : temaEscuro.superficie;
      const cor = tema === "claro" ? estadosClaro[nome] : estadosEscuro[nome];
      const fundo = tema === "claro" ? fundosSuaves.claro[nome] : fundosSuaves.escuro[nome];
      const composto = sobrepor(fundo, base);
      expect(contraste(cor, composto)).toBeGreaterThanOrEqual(4.5);
    });
  }
});

describe("componentes sem cores fixas", () => {
  it("nenhum componente usa hexadecimal ou cor arbitrária do Tailwind", () => {
    const pastas = [join(RAIZ, "src", "app"), join(RAIZ, "src", "ui")];
    const problemas: string[] = [];
    for (const pasta of pastas) {
      for (const arquivo of arquivosTsx(pasta)) {
        const texto = readFileSync(arquivo, "utf8");
        const achados = texto.match(/#[0-9a-fA-F]{3,8}\b|\b(bg|text|border|outline|ring|fill|stroke)-\[#/g);
        if (achados) problemas.push(`${relative(RAIZ, arquivo)}: ${achados.join(", ")}`);
      }
    }
    expect(problemas).toEqual([]);
  });
});

describe("preferência de tema", () => {
  it("reconhece apenas as três opções", () => {
    expect(["claro", "escuro", "automatico"].every(ehPreferencia)).toBe(true);
    expect(ehPreferencia("azul")).toBe(false);
    expect(ehPreferencia(null)).toBe(false);
  });

  it("automático segue o sistema; opções explícitas ignoram o sistema", () => {
    expect(resolverTema("automatico", true)).toBe("escuro");
    expect(resolverTema("automatico", false)).toBe("claro");
    expect(resolverTema("claro", true)).toBe("claro");
    expect(resolverTema("escuro", false)).toBe("escuro");
  });

  it("valor inválido, ausente ou armazenamento com erro vira automático", () => {
    expect(lerPreferencia({ getItem: () => "valor-estranho" })).toBe("automatico");
    expect(lerPreferencia({ getItem: () => null })).toBe("automatico");
    expect(lerPreferencia(null)).toBe("automatico");
    expect(
      lerPreferencia({
        getItem: () => {
          throw new Error("bloqueado");
        },
      }),
    ).toBe("automatico");
  });

  it("grava e lê a mesma chave", () => {
    const guardado = new Map<string, string>();
    const armazenamento = {
      getItem: (k: string) => guardado.get(k) ?? null,
      setItem: (k: string, v: string) => void guardado.set(k, v),
    };
    expect(gravarPreferencia(armazenamento, "escuro")).toBe(true);
    expect(guardado.get(CHAVE_PREFERENCIA)).toBe("escuro");
    expect(lerPreferencia(armazenamento)).toBe("escuro");
  });

  it("gravação com erro não lança exceção", () => {
    const quebrado = {
      setItem: () => {
        throw new Error("cheio");
      },
    };
    expect(gravarPreferencia(quebrado, "claro")).toBe(false);
  });
});

describe("script inicial (sem flash)", () => {
  function executar(armazenado: string | null, sistemaEscuro: boolean, lancaErro = false) {
    const raiz = { dataset: {} as Record<string, string>, style: { colorScheme: "" } };
    const contexto = {
      localStorage: {
        getItem: () => {
          if (lancaErro) throw new Error("bloqueado");
          return armazenado;
        },
      },
      matchMedia: () => ({ matches: sistemaEscuro }),
      document: { documentElement: raiz },
      window: {} as Record<string, unknown>,
    };
    (contexto.window as { matchMedia: unknown }).matchMedia = contexto.matchMedia;
    vm.runInNewContext(SCRIPT_TEMA_INICIAL, contexto);
    return raiz;
  }

  it("sem preferência e sistema escuro: aplica escuro", () => {
    expect(executar(null, true).dataset.tema).toBe("escuro");
  });

  it("preferência claro com sistema escuro: aplica claro", () => {
    expect(executar("claro", true).dataset.tema).toBe("claro");
  });

  it("preferência escuro com sistema claro: aplica escuro", () => {
    const raiz = executar("escuro", false);
    expect(raiz.dataset.tema).toBe("escuro");
    expect(raiz.style.colorScheme).toBe("dark");
  });

  it("valor adulterado cai em automático", () => {
    expect(executar("<script>", false).dataset.tema).toBe("claro");
  });

  it("erro de armazenamento aplica claro sem quebrar a página", () => {
    expect(executar(null, true, true).dataset.tema).toBe("claro");
  });
});
