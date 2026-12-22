import type { Metadata } from "next";
import type { ReactNode } from "react";
import "./globals.css";
import { ProvedorTema } from "@/ui/tema/ProvedorTema";
import { SCRIPT_TEMA_INICIAL } from "@/ui/tema/logica";

export const metadata: Metadata = {
  title: "DevLearning Academy",
  description: "Plataforma de ensino de tecnologia e programação",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    // suppressHydrationWarning: o script inicial altera data-tema antes da hidratação, de propósito.
    <html lang="pt-BR" className="h-full antialiased" suppressHydrationWarning>
      <head>
        <script dangerouslySetInnerHTML={{ __html: SCRIPT_TEMA_INICIAL }} />
      </head>
      <body className="flex min-h-full flex-col bg-fundo text-texto-principal">
        <ProvedorTema>{children}</ProvedorTema>
      </body>
    </html>
  );
}
