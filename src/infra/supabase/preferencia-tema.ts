import { criarClienteNavegador } from "./navegador";
import { ehPreferenciaBanco, type PreferenciaBanco, type RepositorioPreferencia } from "@/ui/tema/sincronizacao";

// Implementação do repositório de preferência de tema sobre profiles.theme_preference.
// Usa o cliente do navegador (chave anônima + sessão do usuário). A segurança está nas
// políticas RLS da tabela profiles, não neste código. Ver migração 0003 e testes 05.
export function criarRepositorioPreferenciaSupabase(): RepositorioPreferencia {
  const cliente = criarClienteNavegador();

  return {
    async usuarioAtual() {
      // getSession lê a sessão local, sem chamada de rede.
      const { data } = await cliente.auth.getSession();
      return data.session?.user.id ?? null;
    },

    async ler(usuarioId) {
      const { data, error } = await cliente.from("profiles").select("theme_preference").eq("id", usuarioId).maybeSingle();
      if (error) throw new Error(`Falha ao ler preferência de tema: ${error.message}`);
      if (!data) return null;
      const valor: unknown = data.theme_preference;
      return ehPreferenciaBanco(valor) ? valor : null;
    },

    async gravar(usuarioId, preferencia: PreferenciaBanco) {
      const { data, error } = await cliente
        .from("profiles")
        .update({ theme_preference: preferencia })
        .eq("id", usuarioId)
        .select("id");
      if (error) throw new Error(`Falha ao gravar preferência de tema: ${error.message}`);
      // Sem erro e sem linha: a RLS filtrou a linha (usuário sem perfil ou sem permissão).
      if (!data || data.length === 0) throw new Error("Preferência não gravada: perfil não encontrado ou sem permissão");
    },

    ouvirSessao(aoMudar) {
      const { data } = cliente.auth.onAuthStateChange((_evento, sessao) => {
        aoMudar(sessao?.user.id ?? null);
      });
      return () => data.subscription.unsubscribe();
    },
  };
}
