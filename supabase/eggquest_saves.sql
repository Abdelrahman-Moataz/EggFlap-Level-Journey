-- EggQuest cloud save, one row per player.
-- Run this in the new project's SQL editor before the signed-in path ships.

create table if not exists public.saves (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  data       jsonb not null,
  updated_at timestamptz not null default now()
);

alter table public.saves enable row level security;

-- A player can only ever touch their own row. The anon key ships inside the
-- web bundle and the APK, so these three policies are the whole fence.
drop policy if exists "read own save"   on public.saves;
drop policy if exists "insert own save" on public.saves;
drop policy if exists "update own save" on public.saves;

create policy "read own save" on public.saves
  for select using (auth.uid() = user_id);

create policy "insert own save" on public.saves
  for insert with check (auth.uid() = user_id);

create policy "update own save" on public.saves
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Keep updated_at honest without trusting the client clock.
create or replace function public.touch_saves_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists saves_touch_updated_at on public.saves;
create trigger saves_touch_updated_at
  before update on public.saves
  for each row execute function public.touch_saves_updated_at();
