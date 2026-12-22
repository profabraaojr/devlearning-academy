-- Esquema inicial da plataforma (revisão 2 — incorpora as Decisões 01 a 05).
-- Status: escrito, ainda não executado em nenhum ambiente. Revisado antes da primeira execução.
-- Convenções: chaves UUID, timestamps em UTC, RLS habilitado em todas as tabelas.
-- Registros de histórico (versões, eventos editoriais, revisões, avaliações e consumo de IA)
-- são imutáveis: não aceitam UPDATE nem DELETE, nem mesmo pelo servidor.

begin;

-- ===========================================================================
-- 1. TIPOS
-- ===========================================================================

-- Papéis globais. 'instrutor' é o instrutor autorizado a avaliar (Decisão 01).
-- 'autor' e 'revisor_pedagogico' separam quem escreve de quem aprova (Decisão 02).
create type public.papel_usuario as enum (
  'aluno', 'autor', 'revisor_pedagogico', 'instrutor', 'administrador'
);

-- Fluxo editorial de aulas (Decisão 02).
create type public.estado_editorial as enum (
  'rascunho', 'em_revisao', 'aprovado', 'publicado', 'revisao_necessaria'
);

-- Estados de avaliação de competências e entregas (Decisão 01).
create type public.estado_avaliacao as enum (
  'nao_iniciado', 'em_andamento', 'aguardando_avaliacao', 'aprovado', 'necessita_revisao'
);

-- Progresso de acesso ao roadmap. Não é domínio de competência.
create type public.estado_progresso as enum ('bloqueado', 'em_andamento', 'concluido');

-- Matriz de competências (Decisão 03).
create type public.dimensao_competencia as enum (
  'pensamento_computacional',
  'logica_programacao',
  'desenvolvimento_web',
  'programacao',
  'engenharia_software',
  'banco_dados',
  'inteligencia_artificial',
  'autonomia_tecnologica'
);

create type public.nivel_dominio as enum ('introducao', 'compreensao', 'aplicacao', 'autonomia');

create type public.tipo_no as enum ('conteudo', 'opcional', 'projeto');
create type public.tipo_exercicio as enum ('objetiva', 'discursiva', 'programacao', 'projeto');
create type public.modo_tutor as enum ('professor', 'depuracao', 'socratico', 'revisor', 'desafio', 'projeto');
create type public.papel_mensagem as enum ('aluno', 'tutor');

-- ===========================================================================
-- 2. FUNÇÕES AUXILIARES
-- ===========================================================================

-- Bloqueia alteração e exclusão de registros de histórico, para qualquer chamador.
create or replace function public.impedir_alteracao_historico()
returns trigger
language plpgsql
as $$
begin
  raise exception 'Registro de histórico é imutável (tabela %)', tg_table_name;
end;
$$;

-- ===========================================================================
-- 3. IDENTIDADE E PAPÉIS
-- ===========================================================================

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  nome_exibicao text not null check (char_length(nome_exibicao) between 2 and 80),
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

create table public.user_roles (
  user_id uuid not null references auth.users (id) on delete cascade,
  papel public.papel_usuario not null,
  concedido_por uuid references auth.users (id) on delete set null,
  concedido_em timestamptz not null default now(),
  primary key (user_id, papel)
);

-- Verifica papel do usuário autenticado. Usada pelas políticas RLS.
-- Definida após a tabela user_roles, porque funções SQL são validadas na criação.
create or replace function public.tem_papel(p public.papel_usuario)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.user_roles
    where user_id = auth.uid() and papel = p
  );
$$;

-- Novo usuário recebe perfil e papel de aluno. Nenhum outro papel é atribuído automaticamente.
create or replace function public.tratar_novo_usuario()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, nome_exibicao)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'nome', 'Estudante'));

  insert into public.user_roles (user_id, papel)
  values (new.id, 'aluno');

  return new;
end;
$$;

create trigger aoCriarUsuario
  after insert on auth.users
  for each row execute function public.tratar_novo_usuario();

-- ===========================================================================
-- 4. TRILHAS, NÓS E PRÉ-REQUISITOS
-- ===========================================================================

create table public.trilhas (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9-]+$'),
  titulo text not null,
  descricao text,
  publicada boolean not null default false,
  criado_por uuid references auth.users (id) on delete set null,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

create table public.nos_roadmap (
  id uuid primary key default gen_random_uuid(),
  trilha_id uuid not null references public.trilhas (id) on delete cascade,
  titulo text not null,
  objetivo text not null,
  tipo public.tipo_no not null default 'conteudo',
  posicao_x integer not null default 0,
  posicao_y integer not null default 0,
  ordem integer not null default 0,
  unique (trilha_id, titulo)
);

-- Aresta A -> B: A é pré-requisito de B.
create table public.arestas_roadmap (
  trilha_id uuid not null references public.trilhas (id) on delete cascade,
  no_origem uuid not null references public.nos_roadmap (id) on delete cascade,
  no_destino uuid not null references public.nos_roadmap (id) on delete cascade,
  primary key (no_origem, no_destino),
  check (no_origem <> no_destino)
);

create or replace function public.validar_aresta_mesma_trilha()
returns trigger
language plpgsql
as $$
begin
  if not exists (
    select 1
    from public.nos_roadmap o
    join public.nos_roadmap d on d.trilha_id = o.trilha_id
    where o.id = new.no_origem
      and d.id = new.no_destino
      and o.trilha_id = new.trilha_id
  ) then
    raise exception 'Origem e destino devem pertencer à mesma trilha';
  end if;
  return new;
end;
$$;

create trigger aoInserirAresta
  before insert or update on public.arestas_roadmap
  for each row execute function public.validar_aresta_mesma_trilha();

-- ===========================================================================
-- 5. AULAS, VERSÕES E FLUXO EDITORIAL (Decisão 02)
-- ===========================================================================

create table public.modulos (
  id uuid primary key default gen_random_uuid(),
  trilha_id uuid not null references public.trilhas (id) on delete cascade,
  titulo text not null,
  ordem integer not null default 0
);

create table public.aulas (
  id uuid primary key default gen_random_uuid(),
  modulo_id uuid not null references public.modulos (id) on delete cascade,
  no_id uuid references public.nos_roadmap (id) on delete set null,
  slug text not null unique check (slug ~ '^[a-z0-9-]+$'),
  titulo text not null,
  objetivos text[] not null default '{}',
  conhecimentos_previos text[] not null default '{}',
  conteudo_markdown text not null default '',
  modelo_playground jsonb not null default '{}'::jsonb,
  autor_id uuid not null references auth.users (id) on delete restrict,
  estado public.estado_editorial not null default 'rascunho',
  -- Versão do conteúdo atual. Incrementada pelo gatilho a cada alteração de conteúdo.
  versao_atual integer not null default 1,
  ordem integer not null default 0,
  atualizado_em timestamptz not null default now()
);

-- Snapshot de cada versão do conteúdo (imutável).
create table public.versoes_aula (
  aula_id uuid not null references public.aulas (id) on delete restrict,
  numero integer not null,
  conteudo jsonb not null,
  autor_id uuid references auth.users (id) on delete set null,
  criado_em timestamptz not null default now(),
  primary key (aula_id, numero)
);

-- Parecer pedagógico sobre uma versão específica (imutável).
create table public.revisoes_pedagogicas (
  id uuid primary key default gen_random_uuid(),
  aula_id uuid not null references public.aulas (id) on delete restrict,
  numero_versao integer not null,
  revisor_id uuid not null references auth.users (id) on delete restrict,
  decisao text not null check (decisao in ('aprovada', 'devolvida')),
  parecer text not null check (char_length(parecer) >= 10),
  criado_em timestamptz not null default now()
);

-- Histórico de transições de estado (imutável, append-only pelo gatilho).
create table public.eventos_editoriais (
  id uuid primary key default gen_random_uuid(),
  aula_id uuid not null references public.aulas (id) on delete restrict,
  numero_versao integer not null,
  de_estado public.estado_editorial,
  para_estado public.estado_editorial not null,
  ator_id uuid references auth.users (id) on delete set null,
  criado_em timestamptz not null default now()
);

create table public.recursos_aula (
  id uuid primary key default gen_random_uuid(),
  aula_id uuid not null references public.aulas (id) on delete cascade,
  tipo text not null check (tipo in ('video', 'artigo', 'imagem', 'referencia')),
  titulo text not null,
  url text,
  caminho_armazenamento text,
  check (url is not null or caminho_armazenamento is not null)
);

-- Gatilho que aplica o fluxo editorial. Vale para todos os chamadores, inclusive administradores.
create or replace function public.controlar_fluxo_editorial()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  conteudo_mudou boolean;
  transicao_valida boolean;
  eh_chamada_de_usuario boolean := auth.uid() is not null;
begin
  -- Criação: sempre começa como rascunho e versão 1. O snapshot e o evento são gravados
  -- pelo gatilho AFTER INSERT, porque a linha da aula ainda não existe neste ponto.
  if tg_op = 'INSERT' then
    if new.estado <> 'rascunho' then
      raise exception 'Aula deve ser criada no estado rascunho';
    end if;
    new.versao_atual := 1;
    return new;
  end if;

  -- Alteração de conteúdo: somente o autor (ou administrador) pode alterá-lo.
  conteudo_mudou := (new.titulo, new.objetivos, new.conteudo_markdown, new.modelo_playground)
    is distinct from (old.titulo, old.objetivos, old.conteudo_markdown, old.modelo_playground);

  if conteudo_mudou and eh_chamada_de_usuario
     and auth.uid() is distinct from new.autor_id
     and not public.tem_papel('administrador') then
    raise exception 'Somente o autor pode alterar o conteúdo da aula';
  end if;

  -- Alteração de conteúdo gera nova versão e reinicia a aprovação.
  if conteudo_mudou then
    new.versao_atual := old.versao_atual + 1;
    insert into public.versoes_aula (aula_id, numero, conteudo, autor_id)
    values (
      new.id, new.versao_atual,
      jsonb_build_object(
        'titulo', new.titulo,
        'objetivos', new.objetivos,
        'conteudo_markdown', new.conteudo_markdown,
        'modelo_playground', new.modelo_playground
      ),
      auth.uid()
    );

    if old.estado = 'publicado' then
      new.estado := 'revisao_necessaria';
    elsif old.estado = 'aprovado' then
      new.estado := 'rascunho';
    end if;
  end if;

  if new.estado is distinct from old.estado then
    transicao_valida := (old.estado, new.estado) in (
      ('rascunho', 'em_revisao'),
      ('em_revisao', 'rascunho'),
      ('em_revisao', 'aprovado'),
      ('aprovado', 'rascunho'),
      ('aprovado', 'publicado'),
      ('publicado', 'aprovado'),
      ('publicado', 'revisao_necessaria'),
      ('revisao_necessaria', 'em_revisao'),
      ('revisao_necessaria', 'rascunho')
    );
    if not transicao_valida then
      raise exception 'Transição editorial não permitida: % -> %', old.estado, new.estado;
    end if;

    -- Papel primeiro: quem não é revisor não aprova, mesmo que exista parecer.
    if new.estado = 'aprovado' and eh_chamada_de_usuario and not public.tem_papel('revisor_pedagogico') then
      raise exception 'Somente revisor pedagógico pode aprovar';
    end if;

    -- Publicação: somente administrador, e somente a partir de aprovação (ver transições acima).
    if new.estado = 'publicado' and eh_chamada_de_usuario and not public.tem_papel('administrador') then
      raise exception 'Somente administrador pode publicar';
    end if;

    -- Aprovação exige parecer favorável de revisor diferente do autor, sobre a versão atual.
    if new.estado = 'aprovado' then
      if not exists (
        select 1 from public.revisoes_pedagogicas r
        where r.aula_id = new.id
          and r.numero_versao = new.versao_atual
          and r.decisao = 'aprovada'
          and r.revisor_id <> new.autor_id
      ) then
        raise exception 'Aprovação exige parecer pedagógico favorável de outro revisor, na versão atual';
      end if;
    end if;

    insert into public.eventos_editoriais (aula_id, numero_versao, de_estado, para_estado, ator_id)
    values (new.id, new.versao_atual, old.estado, new.estado, auth.uid());
  end if;

  new.atualizado_em := now();
  return new;
end;
$$;

create trigger aoMudarAula
  before insert or update on public.aulas
  for each row execute function public.controlar_fluxo_editorial();

-- Após a criação: grava a versão 1 e o evento inicial. A linha já existe neste ponto.
create or replace function public.registrar_criacao_aula()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.versoes_aula (aula_id, numero, conteudo, autor_id)
  values (
    new.id, 1,
    jsonb_build_object(
      'titulo', new.titulo,
      'objetivos', new.objetivos,
      'conteudo_markdown', new.conteudo_markdown,
      'modelo_playground', new.modelo_playground
    ),
    new.autor_id
  );

  insert into public.eventos_editoriais (aula_id, numero_versao, de_estado, para_estado, ator_id)
  values (new.id, 1, null, 'rascunho', auth.uid());

  return new;
end;
$$;

create trigger aoCriarAula
  after insert on public.aulas
  for each row execute function public.registrar_criacao_aula();

-- Validação do parecer: revisor precisa ser diferente do autor e, em chamada de usuário,
-- precisa ser o próprio usuário autenticado com papel de revisor pedagógico.
create or replace function public.validar_revisao_pedagogica()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  autor uuid;
  versao_atual integer;
begin
  select a.autor_id, a.versao_atual into autor, versao_atual
  from public.aulas a where a.id = new.aula_id;

  if new.revisor_id = autor then
    raise exception 'Autor não pode revisar a própria aula';
  end if;

  if new.numero_versao <> versao_atual then
    raise exception 'Parecer deve referenciar a versão atual da aula (%)', versao_atual;
  end if;

  if auth.uid() is not null then
    if new.revisor_id <> auth.uid() or not public.tem_papel('revisor_pedagogico') then
      raise exception 'Parecer deve ser registrado por revisor pedagógico autenticado';
    end if;
  end if;

  return new;
end;
$$;

create trigger aoRegistrarRevisao
  before insert on public.revisoes_pedagogicas
  for each row execute function public.validar_revisao_pedagogica();

-- ===========================================================================
-- 6. EXERCÍCIOS E TENTATIVAS
-- ===========================================================================

create table public.exercicios (
  id uuid primary key default gen_random_uuid(),
  aula_id uuid not null references public.aulas (id) on delete cascade,
  tipo public.tipo_exercicio not null,
  enunciado text not null,
  criterios_aceitacao jsonb not null default '[]'::jsonb,
  testes_publicos jsonb not null default '[]'::jsonb,
  ordem integer not null default 0
);

-- Gabarito separado, sem leitura por alunos. Correção automática ocorre no servidor (Decisão 01).
create table public.gabaritos_exercicio (
  exercicio_id uuid primary key references public.exercicios (id) on delete cascade,
  conteudo jsonb not null,
  atualizado_em timestamptz not null default now()
);

-- Atividade realizada. Não comprova competência por si só.
create table public.tentativas_exercicio (
  id uuid primary key default gen_random_uuid(),
  exercicio_id uuid not null references public.exercicios (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  resposta jsonb not null,
  resultado text not null check (resultado in ('correta', 'incorreta', 'parcial', 'pendente')),
  feedback text,
  -- true apenas quando o resultado foi confirmado no servidor. Testes no navegador ficam em false.
  verificada_no_servidor boolean not null default false,
  criado_em timestamptz not null default now()
);

create index on public.tentativas_exercicio (user_id, exercicio_id, criado_em desc);

-- Conteúdo acessado. Não gera domínio de competência (Decisão 03).
create table public.acessos_aula (
  user_id uuid not null references auth.users (id) on delete cascade,
  aula_id uuid not null references public.aulas (id) on delete cascade,
  primeiro_acesso timestamptz not null default now(),
  ultimo_acesso timestamptz not null default now(),
  primary key (user_id, aula_id)
);

-- ===========================================================================
-- 7. PROJETOS E ENTREGAS
-- ===========================================================================

create table public.projetos (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  titulo text not null check (char_length(titulo) between 1 and 120),
  descricao text,
  e_modelo boolean not null default false,
  publicado_por_admin boolean not null default false,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

create table public.arquivos_projeto (
  id uuid primary key default gen_random_uuid(),
  projeto_id uuid not null references public.projetos (id) on delete cascade,
  caminho text not null,
  linguagem text not null,
  conteudo text not null default '',
  atualizado_em timestamptz not null default now(),
  unique (projeto_id, caminho)
);

-- Entrega formal de um projeto para avaliação de instrutor.
create table public.entregas_projeto (
  id uuid primary key default gen_random_uuid(),
  projeto_id uuid not null references public.projetos (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  resumo text not null check (char_length(resumo) >= 10),
  criado_em timestamptz not null default now()
);

-- ===========================================================================
-- 8. MATRIZ DE COMPETÊNCIAS (Decisão 03)
-- ===========================================================================

create table public.competencias (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9-]+$'),
  nome text not null,
  descricao text not null,
  dimensao public.dimensao_competencia not null,
  objetivos_aprendizagem text[] not null default '{}',
  criterios_avaliacao text[] not null default '{}',
  evidencias_esperadas text[] not null default '{}'
);

create table public.competencias_pre_requisito (
  competencia_id uuid not null references public.competencias (id) on delete cascade,
  requisito_id uuid not null references public.competencias (id) on delete cascade,
  primary key (competencia_id, requisito_id),
  check (competencia_id <> requisito_id)
);

create table public.competencias_no (
  no_id uuid not null references public.nos_roadmap (id) on delete cascade,
  competencia_id uuid not null references public.competencias (id) on delete cascade,
  primary key (no_id, competencia_id)
);

-- Estado atual de cada competência do aluno. Escrito somente pelo gatilho de avaliações.
create table public.competencias_usuario (
  user_id uuid not null references auth.users (id) on delete cascade,
  competencia_id uuid not null references public.competencias (id) on delete cascade,
  estado public.estado_avaliacao not null default 'nao_iniciado',
  nivel_atual public.nivel_dominio,
  ultima_avaliacao_id uuid,
  atualizado_em timestamptz not null default now(),
  primary key (user_id, competencia_id)
);

-- Histórico de avaliações (imutável). Único caminho para domínio de competência.
create table public.avaliacoes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete restrict,
  avaliador_id uuid not null references auth.users (id) on delete restrict,
  competencia_id uuid not null references public.competencias (id) on delete restrict,
  entrega_id uuid references public.entregas_projeto (id) on delete restrict,
  tentativa_id uuid references public.tentativas_exercicio (id) on delete restrict,
  estado public.estado_avaliacao not null
    check (estado in ('em_andamento', 'aprovado', 'necessita_revisao')),
  nivel_proposto public.nivel_dominio not null,
  evidencias jsonb not null default '[]'::jsonb,
  justificativa text not null check (char_length(justificativa) >= 10),
  criado_em timestamptz not null default now(),
  check (entrega_id is not null or tentativa_id is not null),
  check (avaliador_id <> user_id)
);

create index on public.avaliacoes (user_id, competencia_id, criado_em desc);

-- Validações antes de registrar uma avaliação.
create or replace function public.validar_avaliacao()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is not null then
    if new.avaliador_id <> auth.uid() then
      raise exception 'Avaliador deve ser o usuário autenticado';
    end if;
    if not (public.tem_papel('instrutor') or public.tem_papel('administrador')) then
      raise exception 'Somente instrutor autorizado pode avaliar';
    end if;
  end if;

  -- Aprovação exige que os pré-requisitos da competência já estejam aprovados.
  if new.estado = 'aprovado' and exists (
    select 1
    from public.competencias_pre_requisito p
    where p.competencia_id = new.competencia_id
      and not exists (
        select 1 from public.competencias_usuario cu
        where cu.user_id = new.user_id
          and cu.competencia_id = p.requisito_id
          and cu.estado = 'aprovado'
      )
  ) then
    raise exception 'Pré-requisitos da competência ainda não foram aprovados';
  end if;

  return new;
end;
$$;

create trigger aoAvaliar
  before insert on public.avaliacoes
  for each row execute function public.validar_avaliacao();

-- Atualiza o estado atual da competência a partir da avaliação registrada.
create or replace function public.atualizar_competencia_apos_avaliacao()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.competencias_usuario (
    user_id, competencia_id, estado, nivel_atual, ultima_avaliacao_id, atualizado_em
  )
  values (
    new.user_id, new.competencia_id, new.estado,
    case when new.estado = 'aprovado' then new.nivel_proposto else null end,
    new.id, now()
  )
  on conflict (user_id, competencia_id) do update set
    estado = excluded.estado,
    nivel_atual = case
      when excluded.estado = 'aprovado' then excluded.nivel_atual
      else public.competencias_usuario.nivel_atual
    end,
    ultima_avaliacao_id = excluded.ultima_avaliacao_id,
    atualizado_em = now();
  return new;
end;
$$;

create trigger aoRegistrarAvaliacao
  after insert on public.avaliacoes
  for each row execute function public.atualizar_competencia_apos_avaliacao();

-- ===========================================================================
-- 9. MATRÍCULAS E PROGRESSO DE TRILHA
-- ===========================================================================

create table public.matriculas (
  user_id uuid not null references auth.users (id) on delete cascade,
  trilha_id uuid not null references public.trilhas (id) on delete cascade,
  iniciado_em timestamptz not null default now(),
  concluido_em timestamptz,
  primary key (user_id, trilha_id)
);

create table public.progresso_aprendizagem (
  user_id uuid not null references auth.users (id) on delete cascade,
  no_id uuid not null references public.nos_roadmap (id) on delete cascade,
  estado public.estado_progresso not null default 'bloqueado',
  atualizado_em timestamptz not null default now(),
  primary key (user_id, no_id)
);

-- ===========================================================================
-- 10. TUTOR DE IA E CONSUMO (Decisão 04)
-- ===========================================================================

create table public.conversas_tutor (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  aula_id uuid references public.aulas (id) on delete set null,
  modo public.modo_tutor not null default 'professor',
  nivel_assistencia smallint not null default 1 check (nivel_assistencia between 1 and 5),
  criado_em timestamptz not null default now()
);

create table public.mensagens_tutor (
  id uuid primary key default gen_random_uuid(),
  conversa_id uuid not null references public.conversas_tutor (id) on delete cascade,
  papel public.papel_mensagem not null,
  conteudo text not null check (char_length(conteudo) <= 8000),
  criado_em timestamptz not null default now()
);

create index on public.mensagens_tutor (conversa_id, criado_em);

-- Registro de consumo por chamada ao fornecedor de IA (imutável).
create table public.consumo_ia (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  conversa_id uuid references public.conversas_tutor (id) on delete set null,
  provedor text not null,
  modelo text not null,
  tokens_entrada integer not null default 0 check (tokens_entrada >= 0),
  tokens_saida integer not null default 0 check (tokens_saida >= 0),
  status text not null check (status in ('sucesso', 'erro', 'limite_atingido')),
  codigo_erro text,
  criado_em timestamptz not null default now()
);

create index on public.consumo_ia (user_id, criado_em desc);

-- Quantidade de chamadas bem-sucedidas do usuário desde um instante. Usada para limite de uso.
create or replace function public.contar_chamadas_ia(p_user uuid, p_desde timestamptz)
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select count(*)::integer
  from public.consumo_ia
  where user_id = p_user and status = 'sucesso' and criado_em >= p_desde;
$$;

-- ===========================================================================
-- 11. CERTIFICADOS (fora do MVP, previsto no modelo)
-- ===========================================================================

create table public.certificados (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  trilha_id uuid not null references public.trilhas (id) on delete cascade,
  codigo text not null unique,
  emitido_em timestamptz not null default now(),
  unique (user_id, trilha_id)
);

-- ===========================================================================
-- 12. IMUTABILIDADE DOS REGISTROS DE HISTÓRICO
-- ===========================================================================

create trigger aoAlterarVersoes before update or delete on public.versoes_aula
  for each row execute function public.impedir_alteracao_historico();
create trigger aoAlterarRevisoes before update or delete on public.revisoes_pedagogicas
  for each row execute function public.impedir_alteracao_historico();
create trigger aoAlterarEventos before update or delete on public.eventos_editoriais
  for each row execute function public.impedir_alteracao_historico();
create trigger aoAlterarAvaliacoes before update or delete on public.avaliacoes
  for each row execute function public.impedir_alteracao_historico();
create trigger aoAlterarConsumo before update or delete on public.consumo_ia
  for each row execute function public.impedir_alteracao_historico();

-- ===========================================================================
-- 13. ROW LEVEL SECURITY
-- ===========================================================================

alter table public.profiles enable row level security;
alter table public.user_roles enable row level security;
alter table public.trilhas enable row level security;
alter table public.nos_roadmap enable row level security;
alter table public.arestas_roadmap enable row level security;
alter table public.modulos enable row level security;
alter table public.aulas enable row level security;
alter table public.versoes_aula enable row level security;
alter table public.revisoes_pedagogicas enable row level security;
alter table public.eventos_editoriais enable row level security;
alter table public.recursos_aula enable row level security;
alter table public.exercicios enable row level security;
alter table public.gabaritos_exercicio enable row level security;
alter table public.tentativas_exercicio enable row level security;
alter table public.acessos_aula enable row level security;
alter table public.projetos enable row level security;
alter table public.arquivos_projeto enable row level security;
alter table public.entregas_projeto enable row level security;
alter table public.competencias enable row level security;
alter table public.competencias_pre_requisito enable row level security;
alter table public.competencias_no enable row level security;
alter table public.competencias_usuario enable row level security;
alter table public.avaliacoes enable row level security;
alter table public.matriculas enable row level security;
alter table public.progresso_aprendizagem enable row level security;
alter table public.conversas_tutor enable row level security;
alter table public.mensagens_tutor enable row level security;
alter table public.consumo_ia enable row level security;
alter table public.certificados enable row level security;

-- Perfis
create policy "perfil_leitura" on public.profiles
  for select using (id = auth.uid() or public.tem_papel('administrador'));
create policy "perfil_atualizacao_dono" on public.profiles
  for update using (id = auth.uid()) with check (id = auth.uid());

-- Papéis: leitura do próprio; concessão somente por administrador.
create policy "papel_leitura" on public.user_roles
  for select using (user_id = auth.uid() or public.tem_papel('administrador'));
create policy "papel_gestao_admin" on public.user_roles
  for all using (public.tem_papel('administrador'))
  with check (public.tem_papel('administrador'));

-- Estrutura de trilhas: leitura se publicada; escrita por instrutor ou administrador.
create policy "trilhas_leitura" on public.trilhas
  for select using (
    publicada or public.tem_papel('instrutor') or public.tem_papel('administrador')
  );
create policy "trilhas_escrita" on public.trilhas
  for all using (public.tem_papel('instrutor') or public.tem_papel('administrador'))
  with check (public.tem_papel('instrutor') or public.tem_papel('administrador'));

create policy "nos_leitura" on public.nos_roadmap
  for select using (
    exists (select 1 from public.trilhas t where t.id = trilha_id and t.publicada)
    or public.tem_papel('instrutor') or public.tem_papel('administrador')
  );
create policy "nos_escrita" on public.nos_roadmap
  for all using (public.tem_papel('instrutor') or public.tem_papel('administrador'))
  with check (public.tem_papel('instrutor') or public.tem_papel('administrador'));

create policy "arestas_leitura" on public.arestas_roadmap
  for select using (
    exists (select 1 from public.trilhas t where t.id = trilha_id and t.publicada)
    or public.tem_papel('instrutor') or public.tem_papel('administrador')
  );
create policy "arestas_escrita" on public.arestas_roadmap
  for all using (public.tem_papel('instrutor') or public.tem_papel('administrador'))
  with check (public.tem_papel('instrutor') or public.tem_papel('administrador'));

create policy "modulos_leitura" on public.modulos
  for select using (
    exists (select 1 from public.trilhas t where t.id = trilha_id and t.publicada)
    or public.tem_papel('instrutor') or public.tem_papel('administrador')
  );
create policy "modulos_escrita" on public.modulos
  for all using (public.tem_papel('instrutor') or public.tem_papel('administrador'))
  with check (public.tem_papel('instrutor') or public.tem_papel('administrador'));

-- Aulas
-- Leitura: publicadas para todos os autenticados; demais estados para autor, revisor e administrador.
create policy "aulas_leitura" on public.aulas
  for select using (
    estado = 'publicado'
    or autor_id = auth.uid()
    or public.tem_papel('revisor_pedagogico')
    or public.tem_papel('administrador')
  );
-- Criação: somente autor (ou administrador), sempre como autor de si mesmo.
create policy "aulas_criacao" on public.aulas
  for insert with check (
    (public.tem_papel('autor') and autor_id = auth.uid())
    or public.tem_papel('administrador')
  );
-- Edição pelo autor. O gatilho impede mudanças de estado indevidas.
create policy "aulas_edicao_autor" on public.aulas
  for update using (autor_id = auth.uid())
  with check (autor_id = auth.uid());
-- Edição pelo revisor, restrita a aulas em revisão (para aprovar ou devolver).
create policy "aulas_edicao_revisor" on public.aulas
  for update using (public.tem_papel('revisor_pedagogico') and estado = 'em_revisao')
  with check (public.tem_papel('revisor_pedagogico'));
-- Administrador pode operar, mas não ignora o fluxo: o gatilho vale para ele também.
create policy "aulas_edicao_admin" on public.aulas
  for update using (public.tem_papel('administrador'))
  with check (public.tem_papel('administrador'));

-- Versões: autor, revisor e administrador leem. Escrita somente pelo gatilho.
create policy "versoes_leitura" on public.versoes_aula
  for select using (
    exists (
      select 1 from public.aulas a
      where a.id = aula_id
        and (a.autor_id = auth.uid() or public.tem_papel('revisor_pedagogico') or public.tem_papel('administrador'))
    )
  );

-- Revisões: autor, revisores e administrador leem. Criação exige papel de revisor (gatilho valida o restante).
create policy "revisoes_leitura" on public.revisoes_pedagogicas
  for select using (
    exists (
      select 1 from public.aulas a
      where a.id = aula_id
        and (a.autor_id = auth.uid() or public.tem_papel('revisor_pedagogico') or public.tem_papel('administrador'))
    )
  );
create policy "revisoes_criacao" on public.revisoes_pedagogicas
  for insert with check (public.tem_papel('revisor_pedagogico') and revisor_id = auth.uid());

-- Eventos editoriais: leitura por quem participa do fluxo. Escrita somente pelo gatilho.
create policy "eventos_leitura" on public.eventos_editoriais
  for select using (
    exists (
      select 1 from public.aulas a
      where a.id = aula_id
        and (a.autor_id = auth.uid() or public.tem_papel('revisor_pedagogico') or public.tem_papel('administrador'))
    )
  );

-- Recursos e exercícios seguem a aula. Leitura se a aula é visível; escrita pelo autor ou administrador.
create policy "recursos_leitura" on public.recursos_aula
  for select using (
    exists (select 1 from public.aulas a where a.id = aula_id and (
      a.estado = 'publicado' or a.autor_id = auth.uid()
      or public.tem_papel('revisor_pedagogico') or public.tem_papel('administrador')))
  );
create policy "recursos_escrita" on public.recursos_aula
  for all using (
    exists (select 1 from public.aulas a where a.id = aula_id and (
      a.autor_id = auth.uid() or public.tem_papel('administrador')))
  )
  with check (
    exists (select 1 from public.aulas a where a.id = aula_id and (
      a.autor_id = auth.uid() or public.tem_papel('administrador')))
  );

create policy "exercicios_leitura" on public.exercicios
  for select using (
    exists (select 1 from public.aulas a where a.id = aula_id and (
      a.estado = 'publicado' or a.autor_id = auth.uid()
      or public.tem_papel('revisor_pedagogico') or public.tem_papel('administrador')))
  );
create policy "exercicios_escrita" on public.exercicios
  for all using (
    exists (select 1 from public.aulas a where a.id = aula_id and (
      a.autor_id = auth.uid() or public.tem_papel('administrador')))
  )
  with check (
    exists (select 1 from public.aulas a where a.id = aula_id and (
      a.autor_id = auth.uid() or public.tem_papel('administrador')))
  );

-- Gabarito: nunca lido por aluno. Correção automática é feita no servidor com a chave de serviço.
-- Autor acessa gabaritos das próprias aulas; revisor, instrutor e administrador acessam todos.
create policy "gabarito_acesso" on public.gabaritos_exercicio
  for all using (
    exists (
      select 1 from public.exercicios e
      join public.aulas a on a.id = e.aula_id
      where e.id = exercicio_id
        and (
          a.autor_id = auth.uid()
          or public.tem_papel('revisor_pedagogico')
          or public.tem_papel('instrutor')
          or public.tem_papel('administrador')
        )
    )
  )
  with check (
    exists (
      select 1 from public.exercicios e
      join public.aulas a on a.id = e.aula_id
      where e.id = exercicio_id
        and (a.autor_id = auth.uid() or public.tem_papel('administrador'))
    )
  );

-- Tentativas: aluno cria e lê as próprias; instrutor e administrador leem todas.
create policy "tentativas_leitura" on public.tentativas_exercicio
  for select using (
    user_id = auth.uid() or public.tem_papel('instrutor') or public.tem_papel('administrador')
  );
create policy "tentativas_insercao" on public.tentativas_exercicio
  for insert with check (user_id = auth.uid());

-- Acessos a aulas: o próprio usuário registra e lê os seus.
create policy "acessos_dono" on public.acessos_aula
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Projetos: leitura do dono e de modelos publicados; escrita somente do dono.
create policy "projetos_leitura" on public.projetos
  for select using (user_id = auth.uid() or (publicado_por_admin and e_modelo));
create policy "projetos_escrita_dono" on public.projetos
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "arquivos_projeto_leitura" on public.arquivos_projeto
  for select using (
    exists (
      select 1 from public.projetos p
      where p.id = projeto_id and (p.user_id = auth.uid() or (p.publicado_por_admin and p.e_modelo))
    )
  );
create policy "arquivos_projeto_escrita_dono" on public.arquivos_projeto
  for all using (
    exists (select 1 from public.projetos p where p.id = projeto_id and p.user_id = auth.uid())
  )
  with check (
    exists (select 1 from public.projetos p where p.id = projeto_id and p.user_id = auth.uid())
  );

create policy "entregas_leitura" on public.entregas_projeto
  for select using (
    user_id = auth.uid() or public.tem_papel('instrutor') or public.tem_papel('administrador')
  );
create policy "entregas_insercao_dono" on public.entregas_projeto
  for insert with check (user_id = auth.uid());

-- Matriz de competências: leitura pública; gestão pelo administrador.
create policy "competencias_leitura" on public.competencias
  for select using (true);
create policy "competencias_gestao" on public.competencias
  for all using (public.tem_papel('administrador'))
  with check (public.tem_papel('administrador'));

create policy "pre_requisito_leitura" on public.competencias_pre_requisito
  for select using (true);
create policy "pre_requisito_gestao" on public.competencias_pre_requisito
  for all using (public.tem_papel('administrador'))
  with check (public.tem_papel('administrador'));

create policy "competencias_no_leitura" on public.competencias_no
  for select using (true);
create policy "competencias_no_gestao" on public.competencias_no
  for all using (public.tem_papel('administrador'))
  with check (public.tem_papel('administrador'));

-- Estado de competências: aluno lê o próprio; instrutor e administrador leem. Escrita só pelo gatilho.
create policy "competencias_usuario_leitura" on public.competencias_usuario
  for select using (
    user_id = auth.uid() or public.tem_papel('instrutor') or public.tem_papel('administrador')
  );

-- Avaliações: aluno lê as próprias; instrutor e administrador leem e registram.
create policy "avaliacoes_leitura" on public.avaliacoes
  for select using (
    user_id = auth.uid() or public.tem_papel('instrutor') or public.tem_papel('administrador')
  );
create policy "avaliacoes_insercao_instrutor" on public.avaliacoes
  for insert with check (
    avaliador_id = auth.uid()
    and (public.tem_papel('instrutor') or public.tem_papel('administrador'))
    and user_id <> auth.uid()
  );

-- Matrículas e progresso de trilha: dono lê; escrita de progresso só pelo servidor.
create policy "matriculas_dono" on public.matriculas
  for all using (user_id = auth.uid() or public.tem_papel('administrador'))
  with check (user_id = auth.uid());

create policy "progresso_leitura" on public.progresso_aprendizagem
  for select using (user_id = auth.uid() or public.tem_papel('administrador'));

-- Tutor: conversas e mensagens são privadas ao aluno.
create policy "conversas_dono" on public.conversas_tutor
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "mensagens_leitura_dono" on public.mensagens_tutor
  for select using (
    exists (select 1 from public.conversas_tutor c where c.id = conversa_id and c.user_id = auth.uid())
  );

-- Consumo de IA: aluno lê o próprio; administrador lê todos. Escrita só pelo servidor.
create policy "consumo_leitura" on public.consumo_ia
  for select using (user_id = auth.uid() or public.tem_papel('administrador'));

-- Certificados: leitura do dono e do administrador. Emissão pelo servidor.
create policy "certificados_leitura" on public.certificados
  for select using (user_id = auth.uid() or public.tem_papel('administrador'));

commit;
