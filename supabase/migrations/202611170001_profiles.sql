-- Perfis de usuário: complementa auth.users com os dados do cadastro.
-- Aplicar no SQL Editor do Supabase (ou `supabase db push`).

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  email text,
  registration text unique,
  shift text check (shift in ('Matutino', 'Vespertino', 'Noturno')),
  gender text check (gender in ('Feminino', 'Masculino', 'Outro')),
  birth_date date,
  campus text check (campus in ('Ceilândia', 'ESCS', 'Lago Norte', 'Guará', 'Asa Norte', 'Taguatinga')),
  neighborhood text,
  phone text,
  country_code text not null default '+55',
  role text not null default 'student' check (role in ('student', 'admin')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists profiles_role_idx on public.profiles (role);

-- Atualiza updated_at automaticamente.
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- Verificação de administrador sem recorrer à própria tabela com RLS.
-- SECURITY DEFINER evita recursão nas policies de profiles.
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

revoke all on function public.is_admin() from anon;
grant execute on function public.is_admin() to authenticated;

-- Cria o perfil automaticamente quando um usuário é cadastrado no Supabase Auth.
-- Os metadados enviados por Cadastro.signUp são aproveitados aqui.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.profiles (
    id,
    display_name,
    email,
    registration,
    shift,
    gender,
    birth_date,
    campus,
    neighborhood
  )
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data ->> 'display_name', ''), split_part(new.email, '@', 1)),
    new.email,
    nullif(new.raw_user_meta_data ->> 'registration', ''),
    nullif(new.raw_user_meta_data ->> 'shift', ''),
    nullif(new.raw_user_meta_data ->> 'gender', ''),
    case
      when new.raw_user_meta_data ->> 'birth_date' ~ '^\d{4}-\d{2}-\d{2}'
        then (new.raw_user_meta_data ->> 'birth_date')::date
      else null
    end,
    nullif(new.raw_user_meta_data ->> 'campus', ''),
    nullif(new.raw_user_meta_data ->> 'neighborhood', '')
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- RLS: cada usuário lê/edita apenas seu perfil; administradores podem ler todos.
alter table public.profiles enable row level security;

drop policy if exists "Perfil proprio - leitura" on public.profiles;
create policy "Perfil proprio - leitura"
  on public.profiles for select
  to authenticated
  using (id = auth.uid() or public.is_admin());

drop policy if exists "Perfil proprio - insercao" on public.profiles;
create policy "Perfil proprio - insercao"
  on public.profiles for insert
  to authenticated
  with check (id = auth.uid());

drop policy if exists "Perfil proprio - atualizacao" on public.profiles;
create policy "Perfil proprio - atualizacao"
  on public.profiles for update
  to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

grant select, insert, update on public.profiles to authenticated;
