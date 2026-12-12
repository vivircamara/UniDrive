-- Corrige a RPC `admin_dashboard` (criada em 202611170004).
--
-- Bug: os blocos `shifts`, `campuses` e `reasons` usavam
-- `jsonb_agg(jsonb_build_object(..., count(*) ...)) ... group by`, ou seja,
-- um agregado dentro de outro. O Postgres rejeita isso
-- ("aggregate function calls cannot be nested") em TODA chamada, e o app
-- mostrava "Não foi possível carregar os indicadores.". O erro só aparece na
-- execução (PL/pgSQL não valida a semântica ao criar a função), por isso a
-- migration original foi aplicada sem erro.
--
-- Também passa a calcular um status efetivo:
--   * `open` com partida já vencida conta como `no_match` (nada no app marca
--     `no_match`, então "Sem combinação" ficava sempre em zero);
--   * oferta vencida que tem passageiros vinculados não é `no_match`.
-- Linhas arquivadas pelo usuário (`archived_at`) continuam contando.
--
-- O formato do JSON devolvido é o mesmo consumido por DashboardData.fromJson.

create or replace function public.admin_dashboard(
  p_from timestamptz,
  p_to timestamptz,
  p_campus text default null,
  p_shift text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_result jsonb;
begin
  if not public.is_admin() then
    raise exception 'Acesso restrito a administradores'
      using errcode = '42501';
  end if;

  with base as (
    select r.*,
           p.campus,
           p.shift,
           case
             when r.status = 'open'
              and r.departs_at is not null
              and r.departs_at < now()
              and not (
                r.kind = 'offer' and exists (
                  select 1 from public.rides q
                   where q.offer_id = r.id
                     and q.status in ('matched', 'completed')
                )
              )
             then 'no_match'
             else r.status
           end as eff_status
      from public.rides r
      left join public.profiles p on p.id = r.user_id
     where coalesce(r.departs_at, r.created_at) >= p_from
       and coalesce(r.departs_at, r.created_at) <= p_to
       and (p_campus is null or p.campus = p_campus)
       and (p_shift is null or p.shift = p_shift)
  ),
  reports_base as (
    select rr.*, p.campus, p.shift
      from public.ride_reports rr
      left join public.profiles p on p.id = rr.reporter_id
     where rr.created_at >= p_from
       and rr.created_at <= p_to
       and (p_campus is null or p.campus = p_campus)
       and (p_shift is null or p.shift = p_shift)
  )
  select jsonb_build_object(
    'requests', jsonb_build_object(
      'completed', (select count(*) from base where kind = 'request' and eff_status = 'completed'),
      'canceled',  (select count(*) from base where kind = 'request' and eff_status = 'canceled'),
      'no_match',  (select count(*) from base where kind = 'request' and eff_status = 'no_match')
    ),
    'rides', jsonb_build_object(
      'completed', (select count(*) from base where kind = 'offer' and eff_status = 'completed'),
      'canceled',  (select count(*) from base where kind = 'offer' and eff_status = 'canceled'),
      'no_match',  (select count(*) from base where kind = 'offer' and eff_status = 'no_match')
    ),
    'routes', coalesce((
      select jsonb_agg(x order by (x ->> 'requests')::int + (x ->> 'rides')::int desc)
        from (
          select jsonb_build_object(
                   'origin', origin,
                   'destination', destination,
                   'requests', count(*) filter (where kind = 'request'),
                   'rides', count(*) filter (where kind = 'offer')
                 ) as x
            from base
           group by origin, destination
           order by count(*) desc
           limit 10
        ) s
    ), '[]'::jsonb),
    'shifts', coalesce((
      select jsonb_agg(x order by x ->> 'label')
        from (
          select jsonb_build_object(
                   'label', shift,
                   'requests', count(*) filter (where kind = 'request'),
                   'rides', count(*) filter (where kind = 'offer'),
                   'no_match', count(*) filter (where kind = 'request' and eff_status = 'no_match')
                 ) as x
            from base
           where shift is not null
           group by shift
        ) s
    ), '[]'::jsonb),
    'time_buckets', coalesce((
      select jsonb_agg(
               jsonb_build_object('label', bucket, 'requests', requests, 'rides', rides)
               order by bucket
             )
        from (
          select to_char(departs_at at time zone 'America/Sao_Paulo', 'HH24') || 'h' as bucket,
                 count(*) filter (where kind = 'request') as requests,
                 count(*) filter (where kind = 'offer') as rides
            from base
           where departs_at is not null
           group by 1
        ) t
    ), '[]'::jsonb),
    'campuses', coalesce((
      select jsonb_agg(x order by x ->> 'campus')
        from (
          select jsonb_build_object(
                   'campus', campus,
                   'requests', count(*) filter (where kind = 'request'),
                   'rides', count(*) filter (where kind = 'offer'),
                   'canceled_requests', count(*) filter (where kind = 'request' and eff_status = 'canceled')
                 ) as x
            from base
           where campus is not null
           group by campus
        ) s
    ), '[]'::jsonb),
    'drivers', coalesce((
      select jsonb_agg(
               jsonb_build_object(
                 'name', d.name,
                 'rides', d.rides,
                 'reports', coalesce(r.reports, 0),
                 'complaints', coalesce(r.complaints, 0)
               ) order by d.rides desc
             )
        from (
          select b.user_id,
                 coalesce(nullif(p.display_name, ''), split_part(p.email, '@', 1)) as name,
                 count(*) as rides
            from base b
            join public.profiles p on p.id = b.user_id
           where b.kind = 'offer' and b.eff_status = 'completed'
           group by b.user_id, name
           order by rides desc
           limit 10
        ) d
        left join (
          select reported_id,
                 count(*) filter (where not is_complaint) as reports,
                 count(*) filter (where is_complaint) as complaints
            from reports_base
           group by reported_id
        ) r on r.reported_id = d.user_id
    ), '[]'::jsonb),
    'reasons', coalesce((
      select jsonb_agg(x order by (x ->> 'count')::int desc)
        from (
          select jsonb_build_object('label', reason, 'count', count(*)) as x
            from reports_base
           group by reason
        ) s
    ), '[]'::jsonb),
    'reports_total', (select count(*) from reports_base where not is_complaint),
    'complaints_total', (select count(*) from reports_base where is_complaint)
  ) into v_result;

  return v_result;
end;
$$;

revoke all on function public.admin_dashboard(timestamptz, timestamptz, text, text) from anon, public;
grant execute on function public.admin_dashboard(timestamptz, timestamptz, text, text) to authenticated;
