-- Veículos cadastrados pelos motoristas (usado por VehicleService/
-- VehicleRepository e pela tela RegistrarVeiculo).

create table if not exists public.vehicles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type text not null,
  plate text not null,
  brand text not null,
  color text not null,
  capacity smallint not null check (capacity between 1 and 8),
  consumption numeric(5,2) not null check (consumption > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint vehicles_user_id_plate_key unique (user_id, plate)
);

create index if not exists vehicles_user_id_idx on public.vehicles (user_id);

drop trigger if exists vehicles_set_updated_at on public.vehicles;
create trigger vehicles_set_updated_at
  before update on public.vehicles
  for each row execute function public.set_updated_at();

alter table public.vehicles enable row level security;

drop policy if exists "Veiculo proprio - leitura" on public.vehicles;
create policy "Veiculo proprio - leitura"
  on public.vehicles for select
  to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists "Veiculo proprio - insercao" on public.vehicles;
create policy "Veiculo proprio - insercao"
  on public.vehicles for insert
  to authenticated
  with check (user_id = auth.uid());

drop policy if exists "Veiculo proprio - atualizacao" on public.vehicles;
create policy "Veiculo proprio - atualizacao"
  on public.vehicles for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "Veiculo proprio - exclusao" on public.vehicles;
create policy "Veiculo proprio - exclusao"
  on public.vehicles for delete
  to authenticated
  using (user_id = auth.uid());

grant select, insert, update, delete on public.vehicles to authenticated;
