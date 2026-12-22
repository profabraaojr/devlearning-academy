import "server-only";
import { createClient } from "@supabase/supabase-js";
import { lerAmbienteServidor } from "../config/env-servidor";

// Cliente com chave de serviço. Ignora RLS. Uso restrito a código de servidor,
// para preparação de dados e a correção automática de exercícios. Nunca importar
// em componente de cliente nem em rota acessível sem checagem de papel.
export function criarClienteAdministrativo() {
  const ambiente = lerAmbienteServidor();
  return createClient(ambiente.NEXT_PUBLIC_SUPABASE_URL, ambiente.SUPABASE_SERVICE_ROLE_KEY, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
}
