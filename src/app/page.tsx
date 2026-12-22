import { EstadoSupabase } from "@/ui/componentes/estado-supabase";
import { SeletorTema } from "@/ui/tema/SeletorTema";

export default function Home() {
  return (
    <main className="mx-auto flex min-h-screen w-full max-w-3xl flex-col justify-center gap-6 p-6 sm:p-16">
      <header className="flex flex-wrap items-center justify-between gap-4">
        <h1 className="text-2xl font-semibold tracking-tight sm:text-3xl">Plataforma de ensino de tecnologia</h1>
        <SeletorTema />
      </header>

      <section aria-labelledby="exemplo-cartao" className="rounded-[var(--raio-grande)] border border-borda bg-superficie p-6 shadow-[var(--sombra-suave)]">
        <h2 id="exemplo-cartao" className="text-lg font-semibold">Exemplo de superfície</h2>
        <p className="mt-2 text-texto-principal">Texto principal sobre superfície.</p>
        <div className="mt-4 flex flex-wrap gap-3">
          <button type="button" className="rounded-[var(--raio-pequeno)] bg-acao-principal px-4 py-2 font-semibold text-fundo transition-colors motion-reduce:transition-none focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-foco hover:opacity-90 disabled:opacity-50" disabled>
            Ação principal (desativada)
          </button>
          <span className="inline-flex items-center rounded-[var(--raio-pequeno)] border-2 border-recurso-ia px-3 py-2 font-semibold text-recurso-ia">
            Recurso de IA
          </span>
        </div>
      </section>

      <EstadoSupabase />
    </main>
  );
}
