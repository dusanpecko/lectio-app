-- 11.3.1 (6. 12. 2026): /admin/retention — denne počúvali / čítali lectio
-- docs/RETENTION_MERANIE_PLAN.md, bod 3c.
--
-- „Presné“ = zariadenia na verzii 11.3.1+ (otvorenie len v popredí, čítanie
-- a počúvanie lectia merané zvlášť). Staršie verzie sú len v `dau` a sú
-- nadsadené o otvorenia z pushu na pozadí (Android).
-- Hranica „počúval“ / „čítal“ = 30 s za deň (Dušan 6. 12.).

create or replace function public.app_retention_lectio_daily(p_days integer default 30)
returns table(
  day date,
  dau bigint,             -- všetky zariadenia (staré verzie nadsadené)
  precise_devices bigint, -- 11.3.1+ = skutočné otvorenia
  listened bigint,        -- 11.3.1+, počúvanie lectia ≥ 30 s
  read bigint,            -- 11.3.1+, obrazovka lectia ≥ 30 s
  listened_and_read bigint, -- oboje (`both` je rezervované slovo)
  opened_only bigint      -- 11.3.1+, otvorili, ale lectio ani nepočúvali, ani nečítali
)
language sql
security definer
set search_path to 'public'
as $function$
  with days as (
    select generate_series((current_date - (p_days - 1))::date, current_date, interval '1 day')::date as day
  ),
  a as (
    select a.day,
      coalesce(
        (string_to_array(substring(a.app_version from '^\d+\.\d+\.\d+'), '.'))::int[] >= array[11, 3, 1],
        false
      ) as precise,
      coalesce(a.lectio_listen_seconds, 0) >= 30 as ls,
      coalesce(a.lectio_view_seconds, 0) >= 30 as rd
    from app_daily_active a
    where a.day >= current_date - (p_days - 1)
  )
  select d.day,
    count(a.day) as dau,
    count(*) filter (where a.precise) as precise_devices,
    count(*) filter (where a.precise and a.ls) as listened,
    count(*) filter (where a.precise and a.rd) as read,
    count(*) filter (where a.precise and a.ls and a.rd) as listened_and_read,
    count(*) filter (where a.precise and not a.ls and not a.rd) as opened_only
  from days d
  left join a on a.day = d.day
  group by d.day
  order by d.day;
$function$;

revoke all on function public.app_retention_lectio_daily(integer) from public, anon, authenticated;
grant execute on function public.app_retention_lectio_daily(integer) to service_role;
