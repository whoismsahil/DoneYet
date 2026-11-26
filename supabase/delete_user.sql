-- Lets a signed-in person delete their own account from the app, without ever putting the
-- service-role key on the device. SECURITY DEFINER runs this with the function owner's
-- privileges (enough to touch auth.users), but the body only ever deletes auth.uid() — the
-- caller's own row — so no other account can be reached through it.
--
-- Run this once in the Supabase SQL Editor (Dashboard -> SQL Editor -> New query -> paste -> Run).
create or replace function public.delete_user()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from auth.users where id = auth.uid();
end;
$$;

grant execute on function public.delete_user() to authenticated;
