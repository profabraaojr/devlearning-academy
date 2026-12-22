import type { CodigoErroIA } from "./tipos";

// Mensagens nunca incluem chave de API, cabeçalhos ou corpo bruto do fornecedor.
export class ErroIA extends Error {
  readonly codigo: CodigoErroIA;

  constructor(codigo: CodigoErroIA, mensagem: string, options?: { cause?: unknown }) {
    super(mensagem, options);
    this.name = "ErroIA";
    this.codigo = codigo;
  }
}
