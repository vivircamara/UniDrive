-- Caronas oferecidas (kind = 'offer') e solicitações de passageiros
-- (kind = 'request'), usadas por RideRepository e pelo dashboard admin.

create table if not exists public.rides (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null default 'request'
    check (kind in ('offer', 'request')),
  origin text not null,
  destination text not null,
  origin_lat double precision,
  origin_lng double precision,
  destination_lat double precision,
  destination_lng double precision,
  seats smallint not null default 1 check (seats between 1 and 8),
  price_cents integer not null default 0 check (price_cents >= 0),
  status text not null default 'open'
    check (status in ('open', 'matched', 'completed', 'no_match', 'canceled')),
  departs_at timestamptz,
  driver_id uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists rides_kind_status_idx on public.rides (kind, status);
create index if not exists rides_created_at_idx on public.rides (created_at);
create index if not exists rides_user_id_idx on public.rides (user_id);

drop trigger if exists rides_set_updated_at on public.rides;
create trigger rides_set_updated_at
  before update on public.rides
  for each row execute function public.set_updated_at();

-- Denúncias/reclamações associadas a uma carona (alimenta o painel admin).
create table if not exists public.ride_reports (
  id uuid primary key default gen_random_uuid(),
  ride_id uuid not null references public.rides(id) on delete cascade,
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  reported_id uuid not null references public.profiles(id) on delete cascade,
  reason text not null check (reason in (
    'Atraso ou nao comparecimento',
    'Cancelamento em cima da hora',
    'Comportamento inadequado',
    'Direcao perigosa',
    'Veiculo diferente do cadastrado'
  )),
  is_complaint boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists ride_reports_reported_idx
  on public.ride_reports (reported_id, created_at);

alter table public.rides enable row level security;
alter table public.ride_reports enable row level security;

-- Leitura: o próprio usuário vê suas linhas; ofertas abertas são públicas para
-- usuários autenticados (alimenta Descubra); admin vê tudo.
drop policy if exists "Carona - leitura" on public.rides;
create policy "Carona - leitura"
  on public.rides for select
  to authenticated
  using (
    user_id = auth.uid()
    or (kind = 'offer' and status = 'open')
    or public.is_admin()
  );

drop policy if exists "Carona - insercao" on public.rides;
create policy "Carona - insercao"
  on public.rides for insert
  to authenticated
  with check (user_id = auth.uid());

drop policy if exists "Carona - atualizacao" on public.rides;
create policy "Carona - atualizacao"
  on public.rides for update
  to authenticated
  using (user_id = auth.uid() or public.is_admin())
  with check (user_id = auth.uid() or public.is_admin());

drop policy if exists "Carona - exclusao" on public.rides;
create policy "Carona - exclusao"
  on public.rides for delete
  to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists "Report - leitura" on public.ride_reports;
create policy "Report - leitura"
  on public.ride_reports for select
  to authenticated
  using (reporter_id = auth.uid() or public.is_admin());

drop policy if exists "Report - insercao" on public.ride_reports;
create policy "Report - insercao"
  on public.ride_reports for insert
  to authenticated
  with check (reporter_id = auth.uid());

grant select, insert, update, delete on public.rides to authenticated;
grant select, insert on public.ride_reports to authenticated;
