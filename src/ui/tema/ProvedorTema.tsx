"use client";

import { createContext, useCallback, useContext, useEffect, useRef, useState, type ReactNode } from "react";
import { criarRepositorioPreferenciaSupabase } from "@/infra/supabase/preferencia-tema";
import { lerPreferencia, resolverTema, valorColorScheme } from "./logica";
import {
  definirPreferenciaSincronizada,
  sincronizarAoAutenticar,
  type RepositorioPreferencia,
} from "./sincronizacao";
import type { PreferenciaTema, TemaNome } from "./tokens";

type ValorContextoTema = {
  preferencia: PreferenciaTema;
  temaAtivo: TemaNome;
  definirPreferencia: (preferencia: PreferenciaTema) => void;
};

const ContextoTema = createContext<ValorContextoTema | null>(null);

type Propriedades = {
  children: ReactNode;
  // undefined: usa o Supabase. null: somente localStorage (usado em testes).
  repositorio?: RepositorioPreferencia | null;
};

// Estado único do tema. O servidor renderiza "automatico"; o script inicial já aplicou
// o tema correto em data-tema antes da pintura. Depois da montagem, o provedor lê a
// preferência local e, se houver usuário autenticado, sincroniza com o perfil.
export function ProvedorTema({ children, repositorio }: Propriedades) {
  const [preferencia, setPreferencia] = useState<PreferenciaTema>("automatico");
  const [sistemaPrefereEscuro, setSistemaPrefereEscuro] = useState(false);
  // Só aplica o tema depois de ler a preferência real. Sem isso, o primeiro render
  // (com o padrão "automatico") sobrescreveria o tema do script inicial.
  const [lido, setLido] = useState(false);
  const repoRef = useRef<RepositorioPreferencia | null>(null);
  const usuarioRef = useRef<string | null>(null);

  useEffect(() => {
    setPreferencia(lerPreferencia(window.localStorage));
    const consulta = window.matchMedia("(prefers-color-scheme: dark)");
    setSistemaPrefereEscuro(consulta.matches);
    setLido(true);
    const aoMudar = (evento: MediaQueryListEvent) => setSistemaPrefereEscuro(evento.matches);
    consulta.addEventListener("change", aoMudar);
    return () => consulta.removeEventListener("change", aoMudar);
  }, []);

  useEffect(() => {
    const repo = repositorio === undefined ? criarRepositorioPreferenciaSupabase() : repositorio;
    repoRef.current = repo;
    if (!repo) return;

    let ativo = true;

    // Usuário autenticado: sincroniza. Sem usuário (logout): não faz nada no servidor,
    // e a preferência local continua valendo.
    const aoAutenticar = async (usuarioId: string | null) => {
      usuarioRef.current = usuarioId;
      if (!usuarioId) return;
      const resultado = await sincronizarAoAutenticar(repo, usuarioId, window.localStorage);
      if (ativo) setPreferencia(resultado.preferencia);
    };

    repo.usuarioAtual().then(aoAutenticar).catch(() => undefined);
    const pararOuvinte = repo.ouvirSessao((usuarioId) => {
      void aoAutenticar(usuarioId);
    });

    // Ao recuperar a conexão, repete a sincronização pendente.
    const aoVoltarOnline = () => {
      if (usuarioRef.current) void aoAutenticar(usuarioRef.current);
    };
    window.addEventListener("online", aoVoltarOnline);

    return () => {
      ativo = false;
      pararOuvinte();
      window.removeEventListener("online", aoVoltarOnline);
    };
  }, [repositorio]);

  const temaAtivo = resolverTema(preferencia, sistemaPrefereEscuro);

  useEffect(() => {
    if (!lido) return;
    const raiz = document.documentElement;
    raiz.dataset.tema = temaAtivo;
    raiz.style.colorScheme = valorColorScheme(temaAtivo);
  }, [lido, temaAtivo]);

  const definirPreferencia = useCallback((nova: PreferenciaTema) => {
    setPreferencia(nova);
    void definirPreferenciaSincronizada(repoRef.current, usuarioRef.current, nova, window.localStorage);
  }, []);

  return (
    <ContextoTema.Provider value={{ preferencia, temaAtivo, definirPreferencia }}>
      {children}
    </ContextoTema.Provider>
  );
}

export function useTema(): ValorContextoTema {
  const valor = useContext(ContextoTema);
  if (!valor) throw new Error("useTema deve ser usado dentro de ProvedorTema");
  return valor;
}
