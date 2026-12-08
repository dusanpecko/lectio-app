-- 11.3.1 (6. 12. 2026): spoľahlivé meranie v /admin/retention
-- docs/RETENTION_MERANIE_PLAN.md, bod 2b/3a.
--
-- Denné súčty za lectio, oddelene od celkového času v appke:
--   lectio_view_seconds   = čas na obrazovke lectia v popredí (čítanie)
--   lectio_listen_seconds = čas počúvania audia lectia (aj na pozadí)
-- Hranica „čítal“ / „počúval“ = 30 s za deň (Dušan 6. 12.).
-- Nullable: staršie verzie appky ich neposielajú (NULL = neznáme, nie 0).

alter table public.app_daily_active
  add column if not exists lectio_view_seconds integer,
  add column if not exists lectio_listen_seconds integer;

comment on column public.app_daily_active.lectio_view_seconds is
  'Sekundy na obrazovke lectia v popredí (11.3.1+). NULL = staršia verzia appky.';
comment on column public.app_daily_active.lectio_listen_seconds is
  'Sekundy počúvania audia lectia, aj na pozadí (11.3.1+). NULL = staršia verzia appky.';
