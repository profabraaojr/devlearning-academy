import { ErroIA } from "./erros";

/** Fonte de contagem de chamadas. Em produção, consulta a função contar_chamadas_ia no banco. */
export interface ContadorUso {
  chamadasDesde(usuarioId: string, desde: Date): Promise<number>;
}

/** Início do dia em UTC. O limite diário usa a mesma referência em todo o sistema. */
export function inicioDoDiaUtc(agora: Date): Date {
  return new Date(Date.UTC(agora.getUTCFullYear(), agora.getUTCMonth(), agora.getUTCDate()));
}

/** Lança ErroIA("limite_usuario") antes de qualquer chamada ao fornecedor. */
export async function verificarLimiteDiario(
  contador: ContadorUso,
  usuarioId: string,
  limite: number,
  agora: Date = new Date(),
): Promise<void> {
  const usadas = await contador.chamadasDesde(usuarioId, inicioDoDiaUtc(agora));
  if (usadas >= limite) {
    throw new ErroIA("limite_usuario", "Limite diário de uso do tutor atingido. Tente novamente amanhã.");
  }
}
