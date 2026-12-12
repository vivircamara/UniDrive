-- Diagnóstico do painel admin. NÃO é migration: rode no SQL Editor do
-- Supabase, bloco a bloco, e compare com o esperado nos comentários.
-- Nada aqui altera dados (o bloco 4 roda dentro de uma transação desfeita).

-- 1) Quais migrations a CLI registrou (só existe se você usou `supabase db push`).
--    Se der "relation does not exist", as migrations foram coladas no SQL Editor.
select version, name
  from supabase_migrations.schema_migrations
 order by version;

-- 2) A versão da RPC no banco tem o bug de agregados aninhados?
--    Esperado depois da 202611240010: tem_bug = false, tem_status_efetivo = true.
select position('coalesce(shift, ''Não informado'')' in def) > 0 as tem_bug,
       position('eff_status' in def) > 0 as tem_status_efetivo
  from (select pg_get_functiondef(
          'public.admin_dashboard(timestamptz,timestamptz,text,text)'::regprocedure) as def) f;

-- 3) Fuso do banco. Esperado: UTC (a migration 202611240012 depende disso).
show timezone;

-- 4) Executa a RPC como a conta admin, exatamente como o app faz.
--    Antes da correção: ERROR "aggregate function calls cannot be nested".
--    Troque o e-mail se o admin for outra conta.
begin;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', (select id::text from auth.users
             where lower(email) = lower('fernanda.barbosa@undf.edu.br')),
    'role', 'authenticated'
  )::text,
  true
);
select public.admin_dashboard(now() - interval '90 days', now() + interval '1 day');
rollback;

-- 5) O que existe para o painel contar. Se "requests completed" e "no_match"
--    estiverem zerados aqui, o painel também ficará zerado: o app nunca
--    concluía as solicitações dos passageiros nem marcava "sem combinação"
--    (a migration 202611240009 passa a fazer a cascata; a 202611240010
--    conta abertas vencidas como "sem combinação").
select kind, status,
       count(*) as total,
       count(*) filter (where departs_at < now()) as ja_partiram,
       count(*) filter (where departs_at is null) as sem_horario
  from public.rides
 group by kind, status
 order by kind, status;

-- 6) Perfis sem campus/turno não entram nos gráficos por campus/turno.
select count(*) as perfis,
       count(*) filter (where campus is null) as sem_campus,
       count(*) filter (where shift is null) as sem_turno,
       count(*) filter (where role = 'admin') as admins
  from public.profiles;

-- 7) Denúncias: o app ainda não tem tela para registrá-las, então é normal
--    "Denúncias" e "Motivos" aparecerem vazios.
select count(*) as denuncias from public.ride_reports;

-- 8) RPCs acessíveis sem login (deve voltar vazio depois da 202611240011).
select p.proname
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and p.prorettype <> 'trigger'::regtype
   and has_function_privilege('anon', p.oid, 'execute');
