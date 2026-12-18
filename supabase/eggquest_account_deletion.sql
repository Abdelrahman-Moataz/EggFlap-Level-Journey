-- Deleting your own account from inside the game.
-- The anon key ships in the APK, so the client cannot touch auth.users. This
-- function runs as its owner, checks that the caller is signed in, and deletes
-- only that one user. public.saves references auth.users with on delete
-- cascade, so the player's cloud save goes with it in the same statement.

create or replace function public.delete_own_account()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  delete from auth.users where id = me;
end;
$$;

revoke all on function public.delete_own_account() from public, anon;
grant execute on function public.delete_own_account() to authenticated;
