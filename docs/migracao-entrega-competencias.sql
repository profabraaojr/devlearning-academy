-- ===========================================================================
-- Migração 0002: entrega_competencias e auditoria de avaliações
-- Pendência 03 da auditoria técnica. Depende de 0001_schema_inicial.sql.
--
-- Regras aplicadas no banco (valem para qualquer caminho de escrita):
--   - Estudante cria a própria entrega sempre como 'pending', com evidência.
--   - Estudante altera evidências enquanto a entrega está 'pending' ou 'under_review'.
--   - Estudante só reenvia uma entrega 'needs_revision' (volta a 'pending').
--   - Estudante não altera avaliador, parecer, data de avaliação nem o estado,
--     exceto pelo reenvio.
--   - Instrutor ou administrador assume a entrega ('pending' -> 'under_review')
--     e a conclui ('under_review' -> 'approved' | 'needs_revision') somente
--     quando é o mesmo avaliador que a assumiu.
--   - Conclusão exige parecer de ao menos 10 caracteres. A data é definida pelo banco.
--   - Entrega 'approved' é final. Correção exige nova entrega.
--   - Nenhuma entrega pode ser excluída. Toda mudança de estado ou de avaliação
--     gera registro em auditoria_entregas, que é imutável.
--
-- Caminho do servidor (service_role, sem auth.uid()): as mesmas transições
-- valem, e o avaliador informado precisa ter papel de instrutor ou administrador.
--
-- Limitação conhecida: não há modelo de turma. Instrutores enxergam todas as
-- entregas (pendência 3.3 de lacunas-e-riscos.md).
-- ===========================================================================

begin;

-- ---------------------------------------------------------------------------
-- 1. Tabela principal
-- ---------------------------------------------------------------------------

create table public.entrega_competencias (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete restrict,
  competency_id uuid not null references public.competencias (id) on delete restrict,
  project_id uuid references public.projetos (id) on delete restrict,
  evidence jsonb not null default '[]'::jsonb
    check (jsonb_typeof(evidence) = 'array'),
  status text not null default 'pending'
    check (status in ('pending', 'under_review', 'approved', 'needs_revision')),
  reviewer_id uuid references auth.users (id) on delete restrict,
  feedback text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- Ninguém avalia a própria entrega
  check (reviewer_id is null or reviewer_id <> user_id),
  -- Fora de 'pending', sempre há um avaliador responsável
  check (status = 'pending' or reviewer_id is not null),
  -- Conclusão exige avaliador, data e parecer pedagógico
  check (
    status not in ('approved', 'needs_revision')
    or (reviewer_id is not null and reviewed_at is not null
        and char_length(coalesce(feedback, '')) >= 10)
  )
);

create index entrega_competencias_user_id_idx on public.entrega_competencias (user_id);
create index entrega_competencias_competency_id_idx on public.entrega_competencias (competency_id);
create index entrega_competencias_project_id_idx on public.entrega_competencias (project_id);
create index entrega_competencias_status_idx on public.entrega_competencias (status);

-- ---------------------------------------------------------------------------
-- 2. Auditoria (imutável)
-- ---------------------------------------------------------------------------

create table public.auditoria_entregas (
  id uuid primary key default gen_random_uuid(),
  entrega_id uuid not null references public.entrega_competencias (id) on delete restrict,
  ator_id uuid references auth.users (id) on delete restrict,
  evento text not null
    check (evento in ('criada', 'estado_alterado', 'avaliacao_registrada', 'evidencia_alterada')),
  estado_anterior text,
  estado_novo text not null,
  detalhes jsonb not null default '{}'::jsonb,
  criado_em timestamptz not null default now()
);

create index auditoria_entregas_entrega_idx on public.auditoria_entregas (entrega_id, criado_em);

-- ---------------------------------------------------------------------------
-- 3. Validação de transições (todas as escritas passam por aqui)
-- ---------------------------------------------------------------------------

create or replace function public.validar_entrega_competencia()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  v_ator uuid;
begin
  if tg_op = 'INSERT' then
    if v_uid is not null and new.user_id <> v_uid then
      raise exception 'Somente o próprio estudante pode criar a entrega';
    end if;
    if new.status <> 'pending'
       or new.reviewer_id is not null
       or new.feedback is not null
       or new.reviewed_at is not null then
      raise exception 'Nova entrega deve iniciar pendente, sem avaliador, parecer ou data de avaliação';
    end if;
    if (case when jsonb_typeof(new.evidence) = 'array' then jsonb_array_length(new.evidence) else 0 end) = 0 then
      raise exception 'Entrega exige ao menos uma evidência';
    end if;
    return new;
  end if;

  -- UPDATE
  if new.user_id <> old.user_id or new.competency_id <> old.competency_id then
    raise exception 'Estudante e competência da entrega não podem ser alterados';
  end if;

  if old.status = 'approved' then
    raise exception 'Entrega aprovada é final; uma correção exige nova entrega';
  end if;

  new.updated_at := now();

  -- Caminho do estudante dono da entrega
  if v_uid is not null and v_uid = old.user_id then
    if new.reviewer_id is distinct from old.reviewer_id
       or new.feedback is distinct from old.feedback
       or new.reviewed_at is distinct from old.reviewed_at then
      raise exception 'O dono da entrega não pode alterar avaliador, parecer ou data de avaliação';
    end if;

    if new.status = old.status then
      if (new.evidence is distinct from old.evidence or new.project_id is distinct from old.project_id)
         and old.status not in ('pending', 'under_review') then
        raise exception 'Evidências só podem ser alteradas enquanto a entrega não foi concluída';
      end if;
    elsif old.status = 'needs_revision' and new.status = 'pending' then
      if (case when jsonb_typeof(new.evidence) = 'array' then jsonb_array_length(new.evidence) else 0 end) = 0 then
        raise exception 'Reenvio exige ao menos uma evidência';
      end if;
      new.submitted_at := now();
    else
      raise exception 'O dono da entrega não pode alterar o estado da entrega de "%" para "%"', old.status, new.status;
    end if;
    return new;
  end if;

  -- Caminho de avaliação: instrutor, administrador ou servidor
  if v_uid is null then
    v_ator := new.reviewer_id;
    if v_ator is null or not exists (
      select 1 from public.user_roles r
      where r.user_id = v_ator and r.papel in ('instrutor', 'administrador')
    ) then
      raise exception 'Avaliador deve ser instrutor ou administrador';
    end if;
  else
    if not (public.tem_papel('instrutor') or public.tem_papel('administrador')) then
      raise exception 'Somente instrutor ou administrador pode avaliar entregas';
    end if;
    v_ator := v_uid;
  end if;

  if new.evidence is distinct from old.evidence
     or new.project_id is distinct from old.project_id
     or new.submitted_at is distinct from old.submitted_at then
    raise exception 'Somente o estudante pode alterar evidências e projeto';
  end if;

  if old.status = 'pending' and new.status = 'under_review' then
    if new.reviewer_id is distinct from v_ator then
      raise exception 'Ao assumir a entrega, o avaliador deve ser quem executa a operação';
    end if;

  elsif old.status = 'under_review' and new.status in ('approved', 'needs_revision') then
    if old.reviewer_id is distinct from v_ator then
      raise exception 'Somente o instrutor que assumiu a entrega pode concluir a avaliação';
    end if;
    if new.reviewer_id is distinct from old.reviewer_id then
      raise exception 'O avaliador não pode ser trocado na conclusão';
    end if;
    if char_length(coalesce(new.feedback, '')) < 10 then
      raise exception 'Parecer pedagógico é obrigatório (mínimo de 10 caracteres)';
    end if;
    new.reviewed_at := now();

  else
    raise exception 'Transição de "%" para "%" não permitida', old.status, new.status;
  end if;

  return new;
end;
$$;

create trigger aoEscreverEntrega
  before insert or update on public.entrega_competencias
  for each row execute function public.validar_entrega_competencia();

-- Nenhuma entrega é excluída; o registro fica para auditoria.
create or replace function public.impedir_exclusao_entrega()
returns trigger
language plpgsql
as $$
begin
  raise exception 'Entregas não podem ser excluídas: o registro é preservado para auditoria';
end;
$$;

create trigger aoExcluirEntrega
  before delete on public.entrega_competencias
  for each row execute function public.impedir_exclusao_entrega();

-- ---------------------------------------------------------------------------
-- 4. Registro de auditoria (gravado pelo banco, não pelo cliente)
-- ---------------------------------------------------------------------------

create or replace function public.registrar_auditoria_entrega()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_evento text;
begin
  if tg_op = 'INSERT' then
    insert into public.auditoria_entregas (entrega_id, ator_id, evento, estado_anterior, estado_novo, detalhes)
    values (new.id, auth.uid(), 'criada', null, new.status,
            jsonb_build_object('competencia_id', new.competency_id));
    return new;
  end if;

  if new.reviewer_id is distinct from old.reviewer_id
     or new.feedback is distinct from old.feedback
     or new.reviewed_at is distinct from old.reviewed_at then
    v_evento := 'avaliacao_registrada';
  elsif new.status is distinct from old.status then
    v_evento := 'estado_alterado';
  elsif new.evidence is distinct from old.evidence or new.project_id is distinct from old.project_id then
    v_evento := 'evidencia_alterada';
  else
    return new;
  end if;

  insert into public.auditoria_entregas (entrega_id, ator_id, evento, estado_anterior, estado_novo, detalhes)
  values (new.id, auth.uid(), v_evento, old.status, new.status,
          jsonb_build_object(
            'avaliador_id', new.reviewer_id,
            'parecer', new.feedback,
            'evidence', new.evidence,
            'project_id', new.project_id));
  return new;
end;
$$;

create trigger aoRegistrarEntrega
  after insert or update on public.entrega_competencias
  for each row execute function public.registrar_auditoria_entrega();

create trigger aoAlterarAuditoriaEntregas
  before update or delete on public.auditoria_entregas
  for each row execute function public.impedir_alteracao_historico();

-- ---------------------------------------------------------------------------
-- 5. RLS
-- ---------------------------------------------------------------------------

alter table public.entrega_competencias enable row level security;
alter table public.auditoria_entregas enable row level security;

-- Estudante vê as próprias; instrutor e administrador veem as demais.
create policy "entregas_leitura" on public.entrega_competencias
  for select using (
    user_id = auth.uid()
    or public.tem_papel('instrutor')
    or public.tem_papel('administrador')
  );

-- Estudante cria somente a própria entrega.
create policy "entregas_criacao_dono" on public.entrega_competencias
  for insert with check (user_id = auth.uid());

-- Atualização: dono ou avaliador. O gatilho decide o que cada um pode mudar.
create policy "entregas_atualizacao" on public.entrega_competencias
  for update using (
    user_id = auth.uid()
    or public.tem_papel('instrutor')
    or public.tem_papel('administrador')
  ) with check (
    user_id = auth.uid()
    or public.tem_papel('instrutor')
    or public.tem_papel('administrador')
  );

-- Auditoria: visível a quem enxerga a entrega correspondente. Escrita só pelo gatilho.
create policy "auditoria_entregas_leitura" on public.auditoria_entregas
  for select using (
    exists (select 1 from public.entrega_competencias e where e.id = entrega_id)
  );

commit;
