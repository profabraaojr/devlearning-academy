import { describe, expect, it } from "vitest";
import {
  CHAVE_PENDENTE,
  decidirAoAutenticar,
  definirPreferenciaSincronizada,
  paraBanco,
  deBanco,
  sincronizarAoAutenticar,
  type PreferenciaBanco,
  type RepositorioPreferencia,
} from "./sincronizacao";
import { CHAVE_PREFERENCIA } from "./logica";

// Armazenamento em memória com a mesma forma de localStorage.
function armazenamentoFalso(inicial: Record<string, string> = {}) {
  const dados = new Map(Object.entries(inicial));
  return {
    getItem: (k: string) => (dados.has(k) ? dados.get(k)! : null),
    setItem: (k: string, v: string) => void dados.set(k, v),
    removeItem: (k: string) => void dados.delete(k),
    dados,
  };
}

// Repositório falso: guarda o valor "no banco" e pode simular falha de rede.
function repositorioFalso(inicial: PreferenciaBanco | null, falha: "nenhuma" | "ler" | "gravar" = "nenhuma") {
  const estado = { valor: inicial, gravacoes: [] as PreferenciaBanco[] };
  const repo: RepositorioPreferencia = {
    usuarioAtual: async () => "usuario-a",
    ler: async () => {
      if (falha === "ler") throw new Error("rede indisponível");
      return estado.valor;
    },
    gravar: async (_id, preferencia) => {
      if (falha === "gravar") throw new Error("rede indisponível");
      estado.valor = preferencia;
      estado.gravacoes.push(preferencia);
    },
    ouvirSessao: () => () => undefined,
  };
  return { repo, estado };
}

describe("conversão de valores", () => {
  it("mapeia claro/escuro/automatico para light/dark/system e vice-versa", () => {
    expect(paraBanco("claro")).toBe("light");
    expect(paraBanco("escuro")).toBe("dark");
    expect(paraBanco("automatico")).toBe("system");
    expect(deBanco("light")).toBe("claro");
    expect(deBanco("dark")).toBe("escuro");
    expect(deBanco("system")).toBe("automatico");
  });
});

describe("decisão ao autenticar (função pura)", () => {
  it("primeiro login sem preferência local nem remota: usa automático e não grava", () => {
    expect(decidirAoAutenticar({ local: null, remota: null, pendente: false })).toEqual({
      tipo: "usar-remota",
      preferencia: "automatico",
    });
  });

  it("login com preferência local explícita e remota ausente: envia a local", () => {
    expect(decidirAoAutenticar({ local: "escuro", remota: null, pendente: false })).toEqual({
      tipo: "enviar-local",
      preferencia: "escuro",
    });
  });

  it("remota explícita prevalece sobre local explícita (sem pendência)", () => {
    expect(decidirAoAutenticar({ local: "claro", remota: "dark", pendente: false })).toEqual({
      tipo: "usar-remota",
      preferencia: "escuro",
    });
  });

  it("remota 'system' (padrão do banco) não sobrescreve escolha local explícita", () => {
    expect(decidirAoAutenticar({ local: "claro", remota: "system", pendente: false })).toEqual({
      tipo: "enviar-local",
      preferencia: "claro",
    });
  });

  it("mudança pendente prevalece sobre a remota", () => {
    expect(decidirAoAutenticar({ local: "claro", remota: "dark", pendente: true })).toEqual({
      tipo: "enviar-local",
      preferencia: "claro",
    });
  });
});

describe("sincronizarAoAutenticar", () => {
  it("login com preferência gravada no perfil: aplica a remota e grava no navegador", async () => {
    const { repo } = repositorioFalso("light");
    const arm = armazenamentoFalso();
    const r = await sincronizarAoAutenticar(repo, "usuario-a", arm);
    expect(r).toEqual({ preferencia: "claro", status: "sincronizado" });
    expect(arm.dados.get(CHAVE_PREFERENCIA)).toBe("claro");
  });

  it("primeiro login sem preferência anterior: não envia 'system' por padrão nem altera o banco", async () => {
    const { repo, estado } = repositorioFalso("system");
    const arm = armazenamentoFalso();
    const r = await sincronizarAoAutenticar(repo, "usuario-a", arm);
    expect(r.preferencia).toBe("automatico");
    expect(estado.gravacoes).toEqual([]);
  });

  it("mudança feita enquanto autenticado é gravada no perfil", async () => {
    const { repo, estado } = repositorioFalso("system");
    const arm = armazenamentoFalso();
    const r = await definirPreferenciaSincronizada(repo, "usuario-a", "escuro", arm);
    expect(r).toBe("sincronizado");
    expect(estado.valor).toBe("dark");
    expect(arm.dados.get(CHAVE_PREFERENCIA)).toBe("escuro");
  });

  it("logout: a preferência local continua valendo (sem chamada ao banco)", async () => {
    const arm = armazenamentoFalso({ [CHAVE_PREFERENCIA]: "escuro" });
    // Sem usuário autenticado, definirPreferenciaSincronizada só grava localmente.
    const r = await definirPreferenciaSincronizada(null, null, "escuro", arm);
    expect(r).toBe("local");
    expect(arm.dados.get(CHAVE_PREFERENCIA)).toBe("escuro");
  });

  it("falha de rede na leitura: mantém o último valor local válido", async () => {
    const { repo } = repositorioFalso("dark", "ler");
    const arm = armazenamentoFalso({ [CHAVE_PREFERENCIA]: "claro" });
    const r = await sincronizarAoAutenticar(repo, "usuario-a", arm);
    expect(r).toEqual({ preferencia: "claro", status: "offline" });
    expect(arm.dados.get(CHAVE_PREFERENCIA)).toBe("claro");
  });

  it("falha de rede na gravação: guarda pendência e reenvia na próxima sincronização", async () => {
    const falhando = repositorioFalso(null, "gravar");
    const arm = armazenamentoFalso();
    const arq = await definirPreferenciaSincronizada(falhando.repo, "usuario-a", "claro", arm);
    expect(arq).toBe("pendente");
    expect(arm.dados.get(CHAVE_PENDENTE)).toBe("1");

    // Conexão volta: nova sincronização envia a pendência e limpa o marcador.
    const ok = repositorioFalso("system");
    const r = await sincronizarAoAutenticar(ok.repo, "usuario-a", arm);
    expect(r).toEqual({ preferencia: "claro", status: "sincronizado" });
    expect(ok.estado.valor).toBe("light");
    expect(arm.dados.has(CHAVE_PENDENTE)).toBe(false);
  });

  it("valor remoto inválido é tratado como ausente", async () => {
    const repo: RepositorioPreferencia = {
      usuarioAtual: async () => "usuario-a",
      ler: async () => "azul" as unknown as PreferenciaBanco,
      gravar: async () => undefined,
      ouvirSessao: () => () => undefined,
    };
    const arm = armazenamentoFalso({ [CHAVE_PREFERENCIA]: "escuro" });
    const r = await sincronizarAoAutenticar(repo, "usuario-a", arm);
    expect(r.preferencia).toBe("escuro");
  });
});

describe("isolamento entre usuários (contrato do repositório)", () => {
  it("cada chamada usa o identificador do próprio usuário", async () => {
    const lidos: string[] = [];
    const gravados: string[] = [];
    const repo: RepositorioPreferencia = {
      usuarioAtual: async () => null,
      ler: async (id) => {
        lidos.push(id);
        return "system";
      },
      gravar: async (id) => {
        gravados.push(id);
      },
      ouvirSessao: () => () => undefined,
    };
    await sincronizarAoAutenticar(repo, "usuario-a", armazenamentoFalso({ [CHAVE_PREFERENCIA]: "claro" }));
    await sincronizarAoAutenticar(repo, "usuario-b", armazenamentoFalso({ [CHAVE_PREFERENCIA]: "escuro" }));
    expect(lidos).toEqual(["usuario-a", "usuario-b"]);
    expect(gravados).toEqual(["usuario-a", "usuario-b"]);
  });
});
