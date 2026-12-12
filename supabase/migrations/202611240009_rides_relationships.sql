-- Integridade dos relacionamentos de `public.rides`.
--
-- Antes desta migration a solicitação aceita só se ligava à oferta por
-- igualdade de texto (motorista + origem + destino + horário). Isso permitia:
--   * ofertas diferentes com a mesma rota/horário "dividirem" passageiros;
--   * exceder as vagas da oferta (a checagem existia só no app);
--   * o motorista que aceita uma solicitação alterar dono, preço e rota dela;
--   * solicitações `matched` sem motorista após a exclusão do perfil dele;
--   * excluir caronas antigas e, com isso, apagar os números do painel admin.
--
-- O que muda:
--   1. `offer_id`: FK explícita solicitação -> oferta (+ backfill).
--   2. Índices nas FKs sem índice.
--   3. `archived_at`: o usuário "exclui" do histórico sem apagar a linha.
--   4. Trigger de proteção de colunas no UPDATE.
--   5. Trigger de vínculo/capacidade (vagas da oferta garantidas pelo banco).
--   6. Trigger de cascata: oferta concluída/cancelada propaga para os passageiros.
--   7. CHECK: solicitação `matched` exige motorista.
--
-- IMPORTANTE: aplicar antes de publicar a versão do app que envia `offer_id`
-- e usa `archived_at`.

-- ---------------------------------------------------------------------------
-- 1) Vínculo explícito solicitação -> oferta
-- ---------------------------------------------------------------------------
alter table public.rides
  add column if not exists offer_id uuid
    references public.rides(id) on delete set null;

alter table public.rides drop constraint if exists rides_offer_id_kind_check;
alter table public.rides
  add constraint rides_offer_id_kind_check
  check (offer_id is null or (kind = 'request' and offer_id <> id));

-- Backfill: liga cada solicitação já aceita à oferta do mesmo motorista,
-- rota e horário (a regra que o app usava). Em caso de empate, a mais recente.
update public.rides r
   set offer_id = (
     select o.id
       from public.rides o
      where o.kind = 'offer'
        and o.user_id = r.driver_id
        and o.origin = r.origin
        and o.destination = r.destination
        and o.departs_at is not distinct from r.departs_at
      order by o.created_at desc
      limit 1
   )
 where r.kind = 'request'
   and r.driver_id is not null
   and r.offer_id is null;

-- ---------------------------------------------------------------------------
-- 2) Índices em colunas de FK (o Postgres não cria automaticamente)
-- ---------------------------------------------------------------------------
create index if not exists rides_offer_id_idx on public.rides (offer_id);
create index if not exists rides_driver_id_idx on public.rides (driver_id);
create index if not exists ride_reports_ride_id_idx on public.ride_reports (ride_id);
create index if not exists ride_reports_reporter_id_idx on public.ride_reports (reporter_id);

-- ---------------------------------------------------------------------------
-- 3) Arquivamento (substitui o DELETE feito pelo app no histórico)
-- ---------------------------------------------------------------------------
alter table public.rides add column if not exists archived_at timestamptz;

-- ---------------------------------------------------------------------------
-- 7) Solicitação aceita precisa de motorista
-- ---------------------------------------------------------------------------
-- Linhas antigas inconsistentes (motorista removido) viram "sem combinação".
update public.rides
   set status = 'no_match'
 where kind = 'request' and status = 'matched' and driver_id is null;

alter table public.rides drop constraint if exists rides_matched_has_driver_check;
alter table public.rides
  add constraint rides_matched_has_driver_check
  check (kind <> 'request' or status <> 'matched' or driver_id is not null);

-- ---------------------------------------------------------------------------
-- 4) Proteção de colunas no UPDATE
-- ---------------------------------------------------------------------------
-- RLS não restringe colunas. A policy "motorista pode aceitar solicitacao"
-- liberava qualquer coluna de uma solicitação aberta de outro usuário.
-- Regras:
--   * ninguém muda `kind`, `user_id` ou `created_at`;
--   * quem não é o dono (motorista aceitando) só muda status/driver_id/offer_id;
--   * o dono não escolhe motorista nem se coloca como `matched` sozinho
--     (isso só acontece pelo INSERT com `offer_id`, validado em 5);
--   * sem JWT (SQL Editor, service_role) não há restrição.
create or replace function public.rides_guard_update()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  -- Ação referencial: o perfil do motorista foi removido (FK SET NULL).
  if new.kind = 'request' and new.status = 'matched'
     and new.driver_id is null and old.driver_id is not null then
    new.status := 'no_match';
    new.offer_id := null;
  end if;

  if v_uid is null or public.is_admin() then
    return new;
  end if;

  if new.kind is distinct from old.kind
     or new.user_id is distinct from old.user_id
     or new.created_at is distinct from old.created_at then
    raise exception 'Não é permitido alterar o tipo, o dono ou a data de criação da carona.'
      using errcode = '42501';
  end if;

  if v_uid = old.user_id then
    if new.driver_id is distinct from old.driver_id
       or new.offer_id is distinct from old.offer_id
       or (new.status = 'matched' and old.status <> 'matched') then
      raise exception 'O motorista da carona não pode ser definido pelo próprio passageiro.'
        using errcode = '42501';
    end if;
    return new;
  end if;

  -- Outro usuário (motorista aceitando a solicitação).
  if (new.origin, new.destination, new.origin_lat, new.origin_lng,
      new.destination_lat, new.destination_lng, new.seats, new.price_cents,
      new.departs_at, new.archived_at)
     is distinct from
     (old.origin, old.destination, old.origin_lat, old.origin_lng,
      old.destination_lat, old.destination_lng, old.seats, old.price_cents,
      old.departs_at, old.archived_at) then
    raise exception 'Somente o status e o motorista da solicitação podem ser alterados.'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists rides_guard_update on public.rides;
create trigger rides_guard_update
  before update on public.rides
  for each row execute function public.rides_guard_update();

-- ---------------------------------------------------------------------------
-- 5) Vínculo com a oferta + capacidade
-- ---------------------------------------------------------------------------
-- Executa como SECURITY DEFINER para enxergar a oferta e as outras
-- solicitações (a RLS do passageiro não permite) e travar a linha da oferta
-- com FOR UPDATE: duas reservas simultâneas não estouram as vagas.
create or replace function public.rides_check_offer_link()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_offer public.rides%rowtype;
  v_taken integer;
  v_entering boolean;
begin
  -- Ação referencial da FK (perfil do motorista removido): solta o vínculo.
  -- O trigger rides_guard_update ajusta o status em seguida.
  if tg_op = 'UPDATE' and new.driver_id is null and old.driver_id is not null then
    new.offer_id := null;
    return new;
  end if;

  if tg_op = 'INSERT' and auth.uid() is not null
     and new.kind = 'request' and new.status not in ('open', 'matched') then
    raise exception 'Uma solicitação nova deve começar aberta ou vinculada a uma oferta.'
      using errcode = '23514';
  end if;

  if tg_op = 'INSERT' and auth.uid() is not null
     and new.kind = 'request' and new.status = 'matched' and new.offer_id is null then
    raise exception 'Solicitação aceita precisa referenciar a oferta (offer_id).'
      using errcode = '23514';
  end if;

  if new.offer_id is null then
    return new;
  end if;

  select * into v_offer from public.rides where id = new.offer_id for update;
  if not found or v_offer.kind <> 'offer' then
    raise exception 'offer_id deve referenciar uma oferta de carona.'
      using errcode = '23503';
  end if;

  if new.driver_id is distinct from v_offer.user_id then
    raise exception 'O motorista da solicitação deve ser o dono da oferta.'
      using errcode = '23514';
  end if;

  if new.user_id = v_offer.user_id then
    raise exception 'O motorista não pode reservar a própria carona.'
      using errcode = '23514';
  end if;

  -- Só valida vagas quando a linha passa a ocupar lugar na oferta
  -- (evita travar cascatas sobre dados antigos já excedidos).
  v_entering := new.status in ('matched', 'completed') and (
    tg_op = 'INSERT'
    or old.status not in ('matched', 'completed')
    or old.offer_id is distinct from new.offer_id
    or new.seats > old.seats
  );

  if v_entering then
    if v_offer.status <> 'open' then
      raise exception 'Esta carona não está mais disponível.'
        using errcode = 'P0001';
    end if;

    select coalesce(sum(seats), 0) into v_taken
      from public.rides
     where offer_id = new.offer_id
       and status in ('matched', 'completed')
       and id <> new.id;

    if v_taken + new.seats > v_offer.seats then
      raise exception 'Esta carona não possui vagas suficientes (% de % ocupadas).',
        v_taken, v_offer.seats
        using errcode = 'P0001';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists rides_check_offer_link on public.rides;
create trigger rides_check_offer_link
  before insert or update of status, seats, offer_id, driver_id on public.rides
  for each row execute function public.rides_check_offer_link();

-- ---------------------------------------------------------------------------
-- 6) Cascata de status: oferta -> solicitações vinculadas
-- ---------------------------------------------------------------------------
-- O app só altera linhas do próprio usuário, então concluir/cancelar a oferta
-- deixava as solicitações dos passageiros `matched` para sempre (e o painel
-- nunca contava solicitações concluídas).
create or replace function public.rides_cascade_offer_status()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.status in ('completed', 'canceled')
     and new.status is distinct from old.status then
    update public.rides
       set status = new.status
     where offer_id = new.id
       and kind = 'request'
       and status = 'matched';
  end if;
  return null;
end;
$$;

drop trigger if exists rides_cascade_offer_status on public.rides;
create trigger rides_cascade_offer_status
  after update of status on public.rides
  for each row
  when (new.kind = 'offer')
  execute function public.rides_cascade_offer_status();

-- Aplica a cascata às ofertas que já foram concluídas/canceladas.
update public.rides q
   set status = o.status
  from public.rides o
 where q.offer_id = o.id
   and q.kind = 'request'
   and q.status = 'matched'
   and o.status in ('completed', 'canceled');

-- Funções de trigger não devem ser chamadas pela API.
revoke all on function public.rides_guard_update() from public, anon, authenticated;
revoke all on function public.rides_check_offer_link() from public, anon, authenticated;
revoke all on function public.rides_cascade_offer_status() from public, anon, authenticated;
