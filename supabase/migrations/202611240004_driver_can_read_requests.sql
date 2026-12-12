-- Permite que o motorista veja solicitações (requests) vinculadas a ele,
-- para receber notificação/acompanhar passageiros da carona oferecida.
drop policy if exists "Carona - leitura motorista vinculado" on public.rides;
create policy "Carona - leitura motorista vinculado"
  on public.rides for select
  to authenticated
  using (driver_id = auth.uid());