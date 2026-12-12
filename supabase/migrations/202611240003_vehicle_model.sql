-- Adiciona o modelo do veículo usado no cadastro (tela RegistrarVeiculo).

alter table public.vehicles
  add column if not exists model text;

-- Veículos já cadastrados não ficam com o campo nulo.
update public.vehicles
   set model = ''
 where model is null;

alter table public.vehicles
  alter column model set default '';

alter table public.vehicles
  alter column model set not null;
