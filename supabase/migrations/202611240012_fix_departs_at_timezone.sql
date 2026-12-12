-- Corrige `rides.departs_at` gravado com o fuso errado.
--
-- Até esta versão o app enviava `DateTime.toIso8601String()` de um horário
-- LOCAL sem offset (ex.: "2026-12-08T10:00:00.000"). O Postgres interpreta
-- texto sem offset no fuso da sessão, que no Supabase é UTC. Resultado: uma
-- partida às 10:00 de Brasília ficava gravada como 10:00 UTC (07:00 em
-- Brasília). Efeitos: horários do painel admin 3h adiantados/atrasados,
-- filtro de período cortando as últimas 3h do dia e caronas "expirando" 3h
-- antes no app.
--
-- A partir desta versão o app envia UTC (`toUtc()`) e converte para local ao
-- ler. Esta migration reinterpreta os valores antigos como horário de
-- Brasília, convertendo-os para o instante correto.
--
-- Segurança:
--   * só altera dados se o fuso do banco for UTC (caso em que o problema
--     existe); em outro fuso apenas avisa;
--   * NÃO reexecute manualmente: cada execução desloca os horários de novo;
--   * aplique junto com a publicação da nova versão do app. Caronas criadas
--     por versões antigas do app depois desta migration ficarão deslocadas.
--   * `created_at`/`updated_at` vêm de now() no servidor e já estão corretos.

do $$
begin
  if current_setting('TimeZone') not in ('UTC', 'Etc/UTC', 'GMT', 'Etc/GMT', 'UCT', 'Zulu') then
    raise notice 'Fuso do banco é %, não UTC: departs_at não foi alterado.',
      current_setting('TimeZone');
    return;
  end if;

  update public.rides
     set departs_at = (departs_at at time zone 'UTC') at time zone 'America/Sao_Paulo'
   where departs_at is not null;
end;
$$;
