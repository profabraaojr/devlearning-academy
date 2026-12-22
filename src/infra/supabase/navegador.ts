import { createBrowserClient } from "@supabase/ssr";
import { lerAmbientePublico } from "../config/env-publico";

// Cliente para componentes do navegador. Usa apenas a chave anônima, protegida por RLS.
export function criarClienteNavegador() {
  const ambiente = lerAmbientePublico();
  return createBrowserClient(ambiente.NEXT_PUBLIC_SUPABASE_URL, ambiente.NEXT_PUBLIC_SUPABASE_ANON_KEY);
}
