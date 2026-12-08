-- Prosby o modlitbu viditeľné aj pre neprihlásených (len schválené verejné)
grant select on public.intentions to anon;
grant select on public.intention_prayers to anon;

create policy "Anon can view public approved intentions"
  on public.intentions for select to anon
  using (is_public = true and approved = true);

create policy "Anon can view prayers of public intentions"
  on public.intention_prayers for select to anon
  using (exists (
    select 1 from public.intentions i
    where i.id = intention_prayers.intention_id
      and i.is_public = true and i.approved = true
  ));
