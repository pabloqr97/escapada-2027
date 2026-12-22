-- Escapada 2027: ejecutar en un proyecto de Supabase NUEVO (no el de finanzas).
-- La tabla queda cerrada (RLS sin políticas y sin grants): solo se entra por las
-- tres funciones, que exigen conocer el código del grupo que va en el enlace.

create table if not exists public.escapada_people (
  group_code text not null check (group_code ~ '^[a-z0-9]{16,40}$'),
  id uuid not null,
  name text not null check (char_length(name) between 1 and 24),
  color text not null check (color ~ '^#[0-9a-fA-F]{6}$'),
  days date[] not null default '{}' check (cardinality(days) <= 366),
  created_at timestamptz not null default now(),
  primary key (group_code, id)
);
alter table public.escapada_people enable row level security;
revoke all on public.escapada_people from anon, authenticated;

create or replace function public.escapada_get(p_group text)
returns table (id uuid, name text, color text, days date[])
language sql stable security definer set search_path = ''
as $$
  select p.id, p.name, p.color, p.days
  from public.escapada_people p
  where p.group_code = p_group
  order by p.created_at, p.id;
$$;

create or replace function public.escapada_save(p_group text, p_id uuid, p_name text, p_color text, p_days date[])
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (select 1 from public.escapada_people p where p.group_code = p_group and p.id = p_id)
     and (select count(*) from public.escapada_people p where p.group_code = p_group) >= 30 then
    raise exception 'Grupo completo';
  end if;
  insert into public.escapada_people (group_code, id, name, color, days)
  values (p_group, p_id, p_name, p_color, p_days)
  on conflict (group_code, id) do update
    set name = excluded.name, color = excluded.color, days = excluded.days;
end;
$$;

create or replace function public.escapada_delete(p_group text, p_id uuid)
returns void
language sql security definer set search_path = ''
as $$
  delete from public.escapada_people p where p.group_code = p_group and p.id = p_id;
$$;

revoke all on function public.escapada_get(text) from public;
revoke all on function public.escapada_save(text, uuid, text, text, date[]) from public;
revoke all on function public.escapada_delete(text, uuid) from public;
grant execute on function public.escapada_get(text) to anon;
grant execute on function public.escapada_save(text, uuid, text, text, date[]) to anon;
grant execute on function public.escapada_delete(text, uuid) to anon;
