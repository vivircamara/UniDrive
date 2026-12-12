-- Conta passageiros já aceitos/concluídos para uma oferta (ignora RLS do chamador).
-- Necessário porque o passageiro não pode ler solicitações de outros usuários.
create or replace function public.count_offer_passengers(
  p_driver_id uuid,
  p_origin text,
  p_destination text,
  p_departs_at timestamptz
)
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(sum(seats), 0)::integer
  from public.rides
  where kind = 'request'
    and driver_id = p_driver_id
    and origin = p_origin
    and destination = p_destination
    and status in ('matched', 'completed')
    and (
      (p_departs_at is null and departs_at is null)
      or departs_at = p_departs_at
    );
$$;

revoke all on function public.count_offer_passengers(uuid, text, text, timestamptz) from public;
grant execute on function public.count_offer_passengers(uuid, text, text, timestamptz) to authenticated;