"use client";

import { criarClienteNavegador } from "@/infra/supabase/navegador";

// Componente de cliente usado para verificar, no build, que apenas variáveis
// públicas chegam ao navegador. Mostra só o host do projeto, nunca a chave.
export function EstadoSupabase() {
  criarClienteNavegador();
  const host = new URL(process.env.NEXT_PUBLIC_SUPABASE_URL ?? "https://invalido.local").host;
  return (
    <p>
      Supabase configurado em <code>{host}</code>
    </p>
  );
}
