-- Permite que o motorista aceite uma solicitação (request) de outro usuário,
-- vinculando-se como driver e marcando como matched.
drop policy if exists "Carona - motorista pode aceitar solicitacao" on public.rides;
create policy "Carona - motorista pode aceitar solicitacao"
  on public.rides for update
  to authenticated
  using (kind = 'request' and status = 'open')
  with check (kind = 'request' and status = 'matched' and driver_id = auth.uid());