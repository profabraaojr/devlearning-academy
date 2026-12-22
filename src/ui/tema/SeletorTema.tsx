"use client";

import { useTema } from "./ProvedorTema";
import type { PreferenciaTema } from "./tokens";

const OPCOES: { valor: PreferenciaTema; rotulo: string }[] = [
  { valor: "claro", rotulo: "Claro" },
  { valor: "escuro", rotulo: "Escuro" },
  { valor: "automatico", rotulo: "Automático" },
];

// Três botões com aria-pressed. Teclado funciona pelos botões nativos (Tab, Enter, Espaço).
// O estado é indicado por aria-pressed, borda e peso do texto, não só por cor.
export function SeletorTema() {
  const { preferencia, temaAtivo, definirPreferencia } = useTema();
  return (
    <div role="group" aria-label="Aparência" className="inline-flex gap-1 rounded-[var(--raio-medio)] border border-borda bg-superficie p-1">
      {OPCOES.map((opcao) => {
        const ativo = preferencia === opcao.valor;
        return (
          <button
            key={opcao.valor}
            type="button"
            aria-pressed={ativo}
            onClick={() => definirPreferencia(opcao.valor)}
            className={[
              "rounded-[var(--raio-pequeno)] px-3 py-1.5 text-sm transition-colors motion-reduce:transition-none",
              "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-foco",
              ativo
                ? "bg-acao-principal font-semibold text-fundo"
                : "text-texto-principal hover:bg-superficie-secundaria",
            ].join(" ")}
          >
            {opcao.rotulo}
            {ativo && <span className="sr-only"> (selecionado)</span>}
          </button>
        );
      })}
      <span className="sr-only" aria-live="polite">
        Tema em uso: {temaAtivo === "escuro" ? "escuro" : "claro"}
      </span>
    </div>
  );
}
