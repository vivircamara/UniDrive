-- Dados públicos do motorista e do veículo exibidos na tela de detalhes da rota.
--
-- As policies de RLS de `profiles` e `vehicles` só liberam a leitura do próprio
-- registro (ou de administradores). Esta RPC usa SECURITY DEFINER para que o
-- passageiro consiga ver apenas os dados necessários do motorista da oferta,
-- sem expor e-mail, telefone ou outras informações pessoais.

create or replace function public.get_driver_details(p_driver_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_result jsonb;
begin
  select jsonb_build_object(
    'driverName', coalesce(p.display_name, 'Motorista UniDrive'),
    'vehicleType', coalesce(v.type, 'Carro'),
    'brand', coalesce(v.brand, 'Não informado'),
    'color', coalesce(v.color, 'Não informado'),
    'year', coalesce(v.year, 0),
    'plate', coalesce(v.plate, 'Não informado')
  )
  into v_result
  from public.profiles p
  left join lateral (
    select type, brand, color, year, plate
    from public.vehicles
    where user_id = p.id
    order by created_at desc
    limit 1
  ) v on true
  where p.id = p_driver_id;

  if v_result is null then
    return jsonb_build_object(
      'driverName', 'Motorista UniDrive',
      'vehicleType', 'Carro',
      'brand', 'Não informado',
      'color', 'Não informado',
      'year', 0,
      'plate', 'Não informado'
    );
  end if;

  return v_result;
end;
$$;

revoke all on function public.get_driver_details(uuid) from public;
grant execute on function public.get_driver_details(uuid) to authenticated;
