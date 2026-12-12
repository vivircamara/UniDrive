-- Endurecimento de segurança.
--
-- 1) RPCs acessíveis sem login.
--    No Supabase, funções novas em `public` recebem EXECUTE explícito para
--    `anon` (default privileges do projeto). `revoke ... from public` NÃO
--    remove esse grant. Verificado no projeto remoto em 2026-12-08:
--    get_driver_details, count_offer_passengers e get_profile_name
--    respondiam HTTP 200 a chamadas apenas com a chave publicável.
--    get_driver_details devolve nome e placa do motorista.
revoke execute on function public.get_driver_details(uuid) from anon, public;
revoke execute on function public.count_offer_passengers(uuid, text, text, timestamptz) from anon, public;
revoke execute on function public.get_profile_name(uuid) from anon, public;
revoke execute on function public.is_admin() from anon, public;

grant execute on function public.get_driver_details(uuid) to authenticated;
grant execute on function public.count_offer_passengers(uuid, text, text, timestamptz) to authenticated;
grant execute on function public.get_profile_name(uuid) to authenticated;
grant execute on function public.is_admin() to authenticated;

-- 2) get_profile_name: o fallback devolvia a parte local do e-mail de qualquer
--    usuário a qualquer usuário autenticado.
create or replace function public.get_profile_name(p_user_id uuid)
returns text
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select coalesce(
    (select nullif(trim(p.display_name), '') from public.profiles p where p.id = p_user_id),
    'Passageiro UniDrive'
  );
$$;

revoke all on function public.get_profile_name(uuid) from anon, public;
grant execute on function public.get_profile_name(uuid) to authenticated;

-- 3) Denúncias só entre participantes da carona.
--    Antes, qualquer usuário autenticado podia denunciar qualquer outro em
--    qualquer carona, o que distorce o painel admin.
--    Participantes: dono da linha, motorista vinculado e, numa oferta, os
--    passageiros cujas solicitações apontam para ela (`offer_id`).
create or replace function public.is_ride_participant(p_ride_id uuid, p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.rides r
     where r.id = p_ride_id
       and (r.user_id = p_user_id or r.driver_id = p_user_id)
  )
  or exists (
    select 1 from public.rides q
     where q.offer_id = p_ride_id
       and q.user_id = p_user_id
       and q.status in ('matched', 'completed')
  );
$$;

revoke all on function public.is_ride_participant(uuid, uuid) from anon, public;
grant execute on function public.is_ride_participant(uuid, uuid) to authenticated;

drop policy if exists "Report - insercao" on public.ride_reports;
create policy "Report - insercao"
  on public.ride_reports for insert
  to authenticated
  with check (
    reporter_id = auth.uid()
    and reported_id <> reporter_id
    and public.is_ride_participant(ride_id, reporter_id)
    and public.is_ride_participant(ride_id, reported_id)
  );
