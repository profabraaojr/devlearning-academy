import type { PreferenciaTema, TemaNome } from "./tokens";

// Chave usada para visitantes (sem conta). Para usuários autenticados, a preferência
// ainda não é persistida no perfil: a tabela profiles não tem essa coluna e a
// autenticação chega na Subetapa 1B. Ver docs/identidade-visual.md.
export const CHAVE_PREFERENCIA = "devlearning-tema";

export const PREFERENCIAS: readonly PreferenciaTema[] = ["claro", "escuro", "automatico"];

export function ehPreferencia(valor: unknown): valor is PreferenciaTema {
  return typeof valor === "string" && (PREFERENCIAS as readonly string[]).includes(valor);
}

// Converte a preferência e a aparência do sistema no tema efetivo.
export function resolverTema(preferencia: PreferenciaTema, sistemaPrefereEscuro: boolean): TemaNome {
  if (preferencia === "automatico") return sistemaPrefereEscuro ? "escuro" : "claro";
  return preferencia;
}

type ArmazenamentoLeitura = Pick<Storage, "getItem">;
type ArmazenamentoEscrita = Pick<Storage, "setItem">;

// Valor aceito por CSS em color-scheme. "escuro" não é um valor válido.
export function valorColorScheme(tema: TemaNome): "light" | "dark" {
  return tema === "escuro" ? "dark" : "light";
}

// Valor ausente, inválido ou inacessível (modo privado, bloqueio de cookies) vira "automatico".
export function lerPreferencia(armazenamento: ArmazenamentoLeitura | null | undefined): PreferenciaTema {
  try {
    const valor = armazenamento?.getItem(CHAVE_PREFERENCIA);
    return ehPreferencia(valor) ? valor : "automatico";
  } catch {
    return "automatico";
  }
}

export function gravarPreferencia(armazenamento: ArmazenamentoEscrita | null | undefined, preferencia: PreferenciaTema): boolean {
  try {
    armazenamento?.setItem(CHAVE_PREFERENCIA, preferencia);
    return true;
  } catch {
    return false;
  }
}

// Script inline executado antes da primeira pintura, para evitar flash do tema errado.
// Mantém a mesma regra de resolverTema e de lerPreferencia. Coberto por testes que o executam.
export const SCRIPT_TEMA_INICIAL = `(function(){try{var p=localStorage.getItem('${CHAVE_PREFERENCIA}');if(p!=='claro'&&p!=='escuro'&&p!=='automatico')p='automatico';var t=p==='automatico'?(window.matchMedia('(prefers-color-scheme: dark)').matches?'escuro':'claro'):p;var d=document.documentElement;d.dataset.tema=t;d.style.colorScheme=t==='escuro'?'dark':'light';}catch(e){document.documentElement.dataset.tema='claro';document.documentElement.style.colorScheme='light';}})();`;
