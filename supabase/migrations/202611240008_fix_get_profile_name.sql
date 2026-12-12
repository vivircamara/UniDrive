-- Ajuste RPC: coluna correta é display_name
create or replace function public.get_profile_name(p_user_id uuid)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    nullif(trim(p.display_name), ''),
    nullif(split_part(coalesce(p.email, ''), '@', 1), ''),
    'Passageiro UniDrive'
  )
  from public.profiles p
  where p.id = p_user_id;
$$;

revoke all on function public.get_profile_name(uuid) from public;
grant execute on function public.get_profile_name(uuid) to authenticated;