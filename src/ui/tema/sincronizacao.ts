import { gravarPreferencia, lerPreferencia, ehPreferencia } from "./logica";
import type { PreferenciaTema } from "./tokens";

// Sincronização da preferência de tema entre o navegador e o perfil do usuário.
// Regras completas em docs/identidade-visual.md, seção 4.
//
// Fontes:
//   - Visitante: localStorage (único).
//   - Usuário autenticado: profiles.theme_preference é a fonte de verdade, e o
//     localStorage guarda o último valor válido (cache e uso offline).
//
// Valores: o banco usa light | dark | system. A aplicação usa claro | escuro | automatico.

export type PreferenciaBanco = "light" | "dark" | "system";

export const CHAVE_PENDENTE = "devlearning-tema-pendente";

export function paraBanco(preferencia: PreferenciaTema): PreferenciaBanco {
  if (preferencia === "claro") return "light";
  if (preferencia === "escuro") return "dark";
  return "system";
}

export function deBanco(valor: PreferenciaBanco): PreferenciaTema {
  if (valor === "light") return "claro";
  if (valor === "dark") return "escuro";
  return "automatico";
}

export function ehPreferenciaBanco(valor: unknown): valor is PreferenciaBanco {
  return valor === "light" || valor === "dark" || valor === "system";
}

export type Decisao =
  | { tipo: "usar-remota"; preferencia: PreferenciaTema }
  | { tipo: "enviar-local"; preferencia: PreferenciaTema };

// Função pura. Tabela de decisão ao autenticar:
//  1. Mudança feita e não gravada (pendente) prevalece: é a ação mais recente do usuário.
//  2. Remota ausente (sem linha) ou "system": o valor "system" é o padrão do banco,
//     então não conta como escolha. Se houver escolha local explícita, ela é enviada.
//  3. Remota com valor explícito (light ou dark): prevalece sobre a local.
export function decidirAoAutenticar(entrada: {
  local: PreferenciaTema | null;
  remota: PreferenciaBanco | null;
  pendente: boolean;
}): Decisao {
  const { local, remota, pendente } = entrada;
  const localExplicita = local === "claro" || local === "escuro";

  if (pendente && local) return { tipo: "enviar-local", preferencia: local };

  if (remota === null) {
    return localExplicita || local === "automatico"
      ? { tipo: "enviar-local", preferencia: local as PreferenciaTema }
      : { tipo: "usar-remota", preferencia: "automatico" };
  }

  if (remota === "system") {
    return localExplicita
      ? { tipo: "enviar-local", preferencia: local as PreferenciaTema }
      : { tipo: "usar-remota", preferencia: "automatico" };
  }

  return { tipo: "usar-remota", preferencia: deBanco(remota) };
}

// Contrato do repositório remoto. A implementação do Supabase fica em infra/supabase.
export interface RepositorioPreferencia {
  usuarioAtual(): Promise<string | null>;
  ler(usuarioId: string): Promise<PreferenciaBanco | null>;
  gravar(usuarioId: string, preferencia: PreferenciaBanco): Promise<void>;
  ouvirSessao(aoMudar: (usuarioId: string | null) => void): () => void;
}

type Armazenamento = Pick<Storage, "getItem" | "setItem" | "removeItem">;

export function lerPendente(armazenamento: Pick<Storage, "getItem">): boolean {
  try {
    return armazenamento.getItem(CHAVE_PENDENTE) === "1";
  } catch {
    return false;
  }
}

function marcarPendente(armazenamento: Armazenamento, pendente: boolean) {
  try {
    if (pendente) armazenamento.setItem(CHAVE_PENDENTE, "1");
    else armazenamento.removeItem(CHAVE_PENDENTE);
  } catch {
    // Armazenamento indisponível: a pendência fica só em memória até a próxima sessão.
  }
}

export type ResultadoSincronizacao = {
  preferencia: PreferenciaTema;
  // "sincronizado": banco e navegador de acordo.
  // "offline": houve falha; o valor local foi mantido e a sincronização será tentada de novo.
  status: "sincronizado" | "offline";
};

// Executada quando um usuário autenticado é detectado (sessão existente ou login).
export async function sincronizarAoAutenticar(
  repositorio: RepositorioPreferencia,
  usuarioId: string,
  armazenamento: Armazenamento,
): Promise<ResultadoSincronizacao> {
  const local = lerPreferencia(armazenamento);
  const localValida = ehPreferencia(local) ? local : null;
  const pendente = lerPendente(armazenamento);

  let remota: PreferenciaBanco | null;
  try {
    remota = await repositorio.ler(usuarioId);
  } catch {
    // Falha de rede ou de permissão: preserva o último valor local válido.
    return { preferencia: localValida ?? "automatico", status: "offline" };
  }
  if (remota !== null && !ehPreferenciaBanco(remota)) remota = null;

  const decisao = decidirAoAutenticar({ local: localValida, remota, pendente });

  if (decisao.tipo === "usar-remota") {
    gravarPreferencia(armazenamento, decisao.preferencia);
    marcarPendente(armazenamento, false);
    return { preferencia: decisao.preferencia, status: "sincronizado" };
  }

  try {
    await repositorio.gravar(usuarioId, paraBanco(decisao.preferencia));
    marcarPendente(armazenamento, false);
    return { preferencia: decisao.preferencia, status: "sincronizado" };
  } catch {
    marcarPendente(armazenamento, true);
    return { preferencia: decisao.preferencia, status: "offline" };
  }
}

// Executada quando o usuário escolhe uma preferência.
// Sempre grava localmente. Só grava no perfil se houver usuário autenticado.
export async function definirPreferenciaSincronizada(
  repositorio: RepositorioPreferencia | null,
  usuarioId: string | null,
  preferencia: PreferenciaTema,
  armazenamento: Armazenamento,
): Promise<"local" | "sincronizado" | "pendente"> {
  gravarPreferencia(armazenamento, preferencia);
  if (!repositorio || !usuarioId) return "local";
  try {
    await repositorio.gravar(usuarioId, paraBanco(preferencia));
    marcarPendente(armazenamento, false);
    return "sincronizado";
  } catch {
    marcarPendente(armazenamento, true);
    return "pendente";
  }
}
