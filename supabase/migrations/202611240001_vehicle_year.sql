-- Adiciona o ano do veículo usado no cadastro (tela RegistrarVeiculo).

alter table public.vehicles
  add column if not exists year smallint;

-- Veículos já cadastrados recebem o ano corrente como valor inicial.
update public.vehicles
   set year = extract(year from now())::int
 where year is null;

alter table public.vehicles
  alter column year drop default;

alter table public.vehicles
  alter column year set not null;

alter table public.vehicles
  drop constraint if exists vehicles_year_check;

alter table public.vehicles
  add constraint vehicles_year_check check (year between 1900 and 2100);
