// Contrato de provedor de IA. O restante do sistema depende apenas destes tipos,
// nunca do SDK de um fornecedor específico (Decisão 04, ADR-005).

export type FuncionalidadeIA = "tutor" | "analise_codigo" | "avaliacao";

export interface ContextoAula {
  trilha: string;
  aula: string;
  objetivos: string[];
}

export interface ArquivoContexto {
  nome: string;
  conteudo: string;
}

export interface EsquemaSaida<T> {
  nome: string;
  jsonSchema: Record<string, unknown>;
  /** Valida o JSON devolvido pelo modelo. Deve lançar erro se a forma não corresponder. */
  validar: (dados: unknown) => T;
}

export interface RequisicaoIA<T = unknown> {
  /** Identificador interno do usuário. Nunca é enviado ao fornecedor em texto puro. */
  usuarioId: string;
  funcionalidade: FuncionalidadeIA;
  /** Regras pedagógicas e de segurança. Vão em `instructions`. */
  instrucoes: string;
  /** Pedido do estudante, já sanitizado pela camada de aplicação. */
  entrada: string;
  contexto?: ContextoAula;
  /** Arquivos do estudante. Entram delimitados como dados, nunca como instruções. */
  arquivos?: ArquivoContexto[];
  esquemaSaida?: EsquemaSaida<T>;
  maxTokensSaida?: number;
  timeoutMs?: number;
}

export interface UsoTokens {
  entrada: number;
  saida: number;
  total: number;
}

export interface RespostaIA<T = unknown> {
  texto: string;
  dados?: T;
  modelo: string;
  idResposta: string;
  uso: UsoTokens;
}

export interface ProvedorIA {
  gerar<T>(requisicao: RequisicaoIA<T>): Promise<RespostaIA<T>>;
}

export type ResultadoConsumo = "ok" | CodigoErroIA;

export type CodigoErroIA =
  | "autenticacao_fornecedor"
  | "limite_usuario"
  | "limite_fornecedor"
  | "indisponibilidade"
  | "requisicao_invalida"
  | "saida_invalida"
  | "saida_incompleta"
  | "erro_fornecedor";

export interface RegistroConsumo {
  usuarioId: string;
  funcionalidade: FuncionalidadeIA;
  modelo: string;
  idResposta: string | null;
  resultado: ResultadoConsumo;
  tokens: UsoTokens;
  duracaoMs: number;
  registradoEm: Date;
}
