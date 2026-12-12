-- Corrige nome da coluna (profiles usa display_name, não name)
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

-- Permite que usuários autenticados vejam solicitações abertas de outros (feed Descubra).
drop policy if exists "Carona - leitura solicitacoes abertas" on public.rides;
create policy "Carona - leitura solicitacoes abertas"
  on public.rides for select
  to authenticated
  using (kind = 'request' and status = 'open');