import { describe, expect, it, vi } from "vitest";

// O módulo do servidor importa "server-only", que lança erro fora do ambiente de servidor.
vi.mock("server-only", () => ({}));

import { lerAmbientePublico, esquemaPublico } from "./env-publico";
import { lerAmbienteServidor, esquemaServidor } from "./env-servidor";

const publico = {
  NEXT_PUBLIC_SUPABASE_URL: "https://projeto-dev.supabase.co",
  NEXT_PUBLIC_SUPABASE_ANON_KEY: "chave-anonima-de-teste",
};

const servidor = {
  ...publico,
  SUPABASE_SERVICE_ROLE_KEY: "chave-servico-de-teste",
  LIVECODES_APP_URL: "https://livecodes.io",
};

describe("ambiente público", () => {
  it("aceita as duas variáveis públicas válidas", () => {
    expect(lerAmbientePublico(publico)).toEqual(publico);
  });

  it("rejeita URL do Supabase que não é URL", () => {
    expect(() => lerAmbientePublico({ ...publico, NEXT_PUBLIC_SUPABASE_URL: "não-é-url" })).toThrow(
      /NEXT_PUBLIC_SUPABASE_URL/,
    );
  });

  it("rejeita a chave anônima vazia", () => {
    expect(() => lerAmbientePublico({ ...publico, NEXT_PUBLIC_SUPABASE_ANON_KEY: "" })).toThrow(
      /NEXT_PUBLIC_SUPABASE_ANON_KEY/,
    );
  });

  it("não contém nenhuma variável sem prefixo público", () => {
    const chaves = Object.keys(esquemaPublico.shape);
    expect(chaves.every((k) => k.startsWith("NEXT_PUBLIC_"))).toBe(true);
  });

  it("nunca inclui a chave de serviço, mesmo que ela esteja definida", () => {
    const resultado = lerAmbientePublico({ ...publico, SUPABASE_SERVICE_ROLE_KEY: "segredo" } as typeof publico);
    expect(resultado).not.toHaveProperty("SUPABASE_SERVICE_ROLE_KEY");
  });
});

describe("ambiente do servidor", () => {
  it("aceita o conjunto mínimo válido, sem chaves de IA", () => {
    const resultado = lerAmbienteServidor(servidor);
    expect(resultado.SUPABASE_SERVICE_ROLE_KEY).toBe("chave-servico-de-teste");
    expect(resultado.OPENAI_API_KEY).toBeUndefined();
  });

  it("exige a chave de serviço", () => {
    const { SUPABASE_SERVICE_ROLE_KEY: _, ...sem } = servidor;
    expect(() => lerAmbienteServidor(sem)).toThrow(/SUPABASE_SERVICE_ROLE_KEY/);
  });

  it("exige URL do LiveCodes válida", () => {
    expect(() => lerAmbienteServidor({ ...servidor, LIVECODES_APP_URL: "" })).toThrow(/LIVECODES_APP_URL/);
  });

  it("contém todas as variáveis públicas e as de servidor esperadas", () => {
    const chaves = Object.keys(esquemaServidor.shape).sort();
    expect(chaves).toEqual(
      [
        "AI_MODEL",
        "LIVECODES_APP_URL",
        "NEXT_PUBLIC_SUPABASE_ANON_KEY",
        "NEXT_PUBLIC_SUPABASE_URL",
        "OPENAI_API_KEY",
        "SUPABASE_SERVICE_ROLE_KEY",
      ].sort(),
    );
  });
});
