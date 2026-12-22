import "server-only";
import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";
import { lerAmbientePublico } from "../config/env-publico";

// Cliente para Server Components, rotas e ações de servidor. Usa a sessão do usuário
// (cookies), de modo que as políticas RLS valem para quem fez a requisição.
export async function criarClienteServidor() {
  const ambiente = lerAmbientePublico();
  const armazenamento = await cookies();

  return createServerClient(ambiente.NEXT_PUBLIC_SUPABASE_URL, ambiente.NEXT_PUBLIC_SUPABASE_ANON_KEY, {
    cookies: {
      getAll() {
        return armazenamento.getAll();
      },
      setAll(itens) {
        try {
          for (const { name, value, options } of itens) {
            armazenamento.set(name, value, options);
          }
        } catch {
          // Chamado a partir de Server Component, onde cookies são somente leitura.
          // A renovação da sessão acontece no middleware, quando existir.
        }
      },
    },
  });
}
