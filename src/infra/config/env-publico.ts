import { z } from "zod";

// Variáveis que podem ir ao navegador. Só NEXT_PUBLIC_* entra aqui.
// Next.js substitui process.env.NEXT_PUBLIC_* em tempo de build apenas quando
// o acesso é literal, por isso o objeto é montado com cada chave explicitamente.
export const esquemaPublico = z.object({
  NEXT_PUBLIC_SUPABASE_URL: z.url({ message: "NEXT_PUBLIC_SUPABASE_URL deve ser uma URL válida" }),
  NEXT_PUBLIC_SUPABASE_ANON_KEY: z.string().min(1, "NEXT_PUBLIC_SUPABASE_ANON_KEY é obrigatória"),
});

export type AmbientePublico = z.infer<typeof esquemaPublico>;

export function lerAmbientePublico(
  fonte: Record<string, string | undefined> = {
    NEXT_PUBLIC_SUPABASE_URL: process.env.NEXT_PUBLIC_SUPABASE_URL,
    NEXT_PUBLIC_SUPABASE_ANON_KEY: process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY,
  },
): AmbientePublico {
  const resultado = esquemaPublico.safeParse(fonte);
  if (!resultado.success) {
    const problemas = resultado.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`);
    throw new Error(`Ambiente público inválido: ${problemas.join("; ")}`);
  }
  return resultado.data;
}
