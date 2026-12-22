-- Migração 0003: preferência de tema no perfil.
-- Independente das migrações 0001 e 0002. Não altera políticas RLS existentes.
--
-- Efeito sobre dados existentes: a coluna é adicionada com default 'system'. Em
-- PostgreSQL, um default constante não reescreve a tabela; perfis existentes passam a
-- ter 'system', que é o comportamento pedido (seguir o sistema operacional).
-- Nenhum outro valor é alterado.
--
-- Políticas que já protegem a coluna (0001, sem mudança):
--   perfil_leitura: o próprio usuário, ou administrador.
--   perfil_atualizacao_dono: UPDATE somente quando id = auth.uid().
-- Usuário não autenticado tem auth.uid() nulo, então nenhuma linha passa nas políticas.

begin;

alter table public.profiles
  add column if not exists theme_preference text not null default 'system'
  constraint profiles_theme_preference_check
  check (theme_preference in ('light', 'dark', 'system'));

comment on column public.profiles.theme_preference is
  'Preferência de aparência do usuário: light, dark ou system (seguir o sistema). Editável somente pelo próprio usuário.';

commit;
