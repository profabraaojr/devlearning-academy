import "server-only";
import { z } from "zod";
import { esquemaPublico } from "./env-publico";

// Variáveis exclusivas do servidor. O import de "server-only" impede que este
// módulo seja incluído em qualquer bundle de cliente.
export const esquemaServidor = esquemaPublico.extend({
  SUPABASE_SERVICE_ROLE_KEY: z.string().min(1, "SUPABASE_SERVICE_ROLE_KEY é obrigatória"),
  LIVECODES_APP_URL: z.url({ message: "LIVECODES_APP_URL deve ser uma URL válida" }),
  // Opcionais nesta etapa: só o tutor (Etapa 2) as usa. O adaptador OpenAI valida na chamada.
  OPENAI_API_KEY: z.string().min(1).optional(),
  AI_MODEL: z.string().min(1).optional(),
});

export type AmbienteServidor = z.infer<typeof esquemaServidor>;

export function lerAmbienteServidor(
  fonte: Record<string, string | undefined> = process.env,
): AmbienteServidor {
  const resultado = esquemaServidor.safeParse(fonte);
  if (!resultado.success) {
    const problemas = resultado.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`);
    throw new Error(`Ambiente do servidor inválido: ${problemas.join("; ")}`);
  }
  return resultado.data;
}
