-- Promove a conta institucional fernanda.barbosa@undf.edu.br a administradora.
-- Aplicar no SQL Editor do Supabase (ou `supabase db push`).
--
-- O botão "Gerenciamento do UniDrive" em lib/screens/conta.dart aparece quando
-- `public.profiles.role = 'admin'`; a RPC `admin_dashboard` valida o mesmo papel
-- no banco. Esta migration é idempotente: pode ser executada mais de uma vez.

-- 1) Garante que exista um perfil para a conta e define o papel de admin.
--    Contas criadas antes do trigger `on_auth_user_created` podem não ter linha
--    em `profiles`, então o insert abaixo também cobre esse caso.
insert into public.profiles (
  id,
  display_name,
  email,
  registration,
  shift,
  gender,
  birth_date,
  campus,
  neighborhood,
  role
)
select
  u.id,
  coalesce(
    nullif(u.raw_user_meta_data ->> 'display_name', ''),
    split_part(u.email, '@', 1)
  ),
  u.email,
  nullif(u.raw_user_meta_data ->> 'registration', ''),
  case
    when u.raw_user_meta_data ->> 'shift' in ('Matutino', 'Vespertino', 'Noturno')
      then u.raw_user_meta_data ->> 'shift'
  end,
  case
    when u.raw_user_meta_data ->> 'gender' in ('Feminino', 'Masculino', 'Outro')
      then u.raw_user_meta_data ->> 'gender'
  end,
  case
    when u.raw_user_meta_data ->> 'birth_date' ~ '^\d{4}-\d{2}-\d{2}'
      then (u.raw_user_meta_data ->> 'birth_date')::date
  end,
  case
    when u.raw_user_meta_data ->> 'campus' in (
      'Ceilândia', 'ESCS', 'Lago Norte', 'Guará', 'Asa Norte', 'Taguatinga'
    )
      then u.raw_user_meta_data ->> 'campus'
  end,
  nullif(u.raw_user_meta_data ->> 'neighborhood', ''),
  'admin'
from auth.users u
where lower(u.email) = lower('fernanda.barbosa@undf.edu.br')
on conflict (id) do update
  set role = 'admin';

-- 2) Falha de forma visível se a conta ainda não existir no Auth: sem
--    auth.users não há como conceder o papel.
do $$
begin
  if not exists (
    select 1
    from public.profiles p
    join auth.users u on u.id = p.id
    where lower(u.email) = lower('fernanda.barbosa@undf.edu.br')
      and p.role = 'admin'
  ) then
    raise exception
      'Conta fernanda.barbosa@undf.edu.br não encontrada em auth.users. Cadastre-a antes de aplicar esta migration.';
  end if;
end;
$$;

-- 3) Impede autopromoção: a partir daqui o cliente autenticado só pode
--    atualizar/inserir os campos do perfil, nunca a coluna `role`.
--    (A policy de UPDATE permite editar a própria linha, então a restrição
--    precisa estar nos privilégios de coluna.)
revoke update on public.profiles from authenticated;
grant update (
  display_name,
  email,
  registration,
  shift,
  gender,
  birth_date,
  campus,
  neighborhood,
  phone,
  country_code
) on public.profiles to authenticated;

revoke insert on public.profiles from authenticated;
grant insert (
  id,
  display_name,
  email,
  registration,
  shift,
  gender,
  birth_date,
  campus,
  neighborhood,
  phone,
  country_code
) on public.profiles to authenticated;

-- Conferência:
-- select p.id, p.email, p.role
--   from public.profiles p
--   join auth.users u on u.id = p.id
--  where lower(u.email) = lower('fernanda.barbosa@undf.edu.br');
