-- Apply in the Supabase SQL editor. The site is configured with the anon key only.
create extension if not exists pgcrypto;
create extension if not exists btree_gist;
create type public.team_role as enum ('owner','admin');
create table public.profiles(id uuid primary key references auth.users(id) on delete cascade, role public.team_role not null, display_name text, created_at timestamptz not null default now());
create table public.services(id uuid primary key default gen_random_uuid(), name text not null, description text not null default '', duration_minutes int not null check(duration_minutes between 10 and 600), price_kgs numeric(10,2) check(price_kgs is null or price_kgs>=0), image_url text, is_published boolean not null default false, sort_order int not null default 0, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table public.masters(id uuid primary key default gen_random_uuid(), name text not null, specialty text not null default '', photo_url text, bio text not null default '', is_active boolean not null default true, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table public.master_services(master_id uuid not null references public.masters on delete cascade, service_id uuid not null references public.services on delete cascade, primary key(master_id,service_id));
create table public.schedules(id uuid primary key default gen_random_uuid(), master_id uuid not null references public.masters on delete cascade, weekday smallint check(weekday between 0 and 6), work_date date, starts_at time, ends_at time, break_starts time, break_ends time, is_day_off boolean not null default false, note text, check(weekday is not null or work_date is not null), check(starts_at is null or ends_at>starts_at));
create index schedules_master_day on public.schedules(master_id,weekday,work_date);
create unique index schedules_weekday_unique on public.schedules(master_id,weekday) where work_date is null;
create unique index schedules_date_unique on public.schedules(master_id,work_date) where work_date is not null;
create table public.schedule_blocks(id uuid primary key default gen_random_uuid(),master_id uuid not null references public.masters on delete cascade,starts_at timestamptz not null,ends_at timestamptz not null,reason text not null default '',check(ends_at>starts_at),created_at timestamptz not null default now());
alter table public.schedule_blocks enable row level security;
grant select,insert,update,delete on public.schedule_blocks to authenticated;
create table public.clients(id uuid primary key default gen_random_uuid(), name text not null, phone text not null unique, booking_count int not null default 0, last_visit date, admin_notes text not null default '', created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table public.bookings(id uuid primary key default gen_random_uuid(), client_id uuid not null references public.clients on delete restrict, client_name text not null, phone text not null, service_id uuid not null references public.services on delete restrict, master_id uuid references public.masters on delete set null, booking_date date not null, booking_time time not null, price_kgs numeric(10,2), booked_slot tstzrange not null, status text not null default 'new' check(status in ('new','confirmed','visited','completed','cancelled','rejected')), note text not null default '', created_at timestamptz not null default now(), updated_at timestamptz not null default now(), exclude using gist(master_id with =,booked_slot with &&) where(status in ('new','confirmed','visited')));
create index bookings_date_idx on public.bookings(booking_date,booking_time);
create index bookings_client_idx on public.bookings(client_id,booking_date desc);
create index bookings_status_idx on public.bookings(status);
create table public.portfolio(id uuid primary key default gen_random_uuid(), image_url text not null, category text not null check(category in ('minimal','french','design','solid')), caption text not null default '', is_published boolean not null default false, created_at timestamptz not null default now());
create table public.reviews(id uuid primary key default gen_random_uuid(), client_name text not null, body text not null, is_published boolean not null default false, created_at timestamptz not null default now());
create table public.studio_settings(id int primary key default 1 check(id=1), name text not null default 'Nailsday', address text not null default '', phone text not null default '', whatsapp text not null default '', instagram text not null default '', hours text not null default '', logo_url text, updated_at timestamptz not null default now());
insert into public.studio_settings(id) values(1) on conflict do nothing;
create or replace function public.is_team() returns boolean language sql stable security definer set search_path=public as $$ select exists(select 1 from public.profiles where id=auth.uid()) $$;
create or replace function public.is_owner() returns boolean language sql stable security definer set search_path=public as $$ select exists(select 1 from public.profiles where id=auth.uid() and role='owner') $$;
alter table public.profiles enable row level security;
alter table public.services enable row level security; alter table public.masters enable row level security; alter table public.master_services enable row level security; alter table public.schedules enable row level security; alter table public.clients enable row level security; alter table public.bookings enable row level security; alter table public.portfolio enable row level security; alter table public.reviews enable row level security; alter table public.studio_settings enable row level security;
grant select on public.profiles to authenticated;
create policy profiles_self_read on public.profiles for select to authenticated using(id=auth.uid() or public.is_owner());
create policy schedule_blocks_team_only on public.schedule_blocks for all to authenticated using(public.is_team()) with check(public.is_team());
create policy services_public_read on public.services for select to anon,authenticated using(is_published or public.is_team());
create policy services_team_write on public.services for all to authenticated using(public.is_team()) with check(public.is_team());
create policy masters_public_read on public.masters for select to anon,authenticated using(is_active or public.is_team());
create policy masters_team_write on public.masters for all to authenticated using(public.is_team()) with check(public.is_team());
create policy master_services_public_read on public.master_services for select to anon,authenticated using(true);
create policy master_services_team_write on public.master_services for all to authenticated using(public.is_team()) with check(public.is_team());
create policy schedules_team_only on public.schedules for all to authenticated using(public.is_team()) with check(public.is_team());
create policy clients_team_only on public.clients for all to authenticated using(public.is_team()) with check(public.is_team());
create policy bookings_team_only on public.bookings for all to authenticated using(public.is_team()) with check(public.is_team());
create policy portfolio_public_read on public.portfolio for select to anon,authenticated using(is_published or public.is_team());
create policy portfolio_team_write on public.portfolio for all to authenticated using(public.is_team()) with check(public.is_team());
create policy reviews_public_read on public.reviews for select to anon,authenticated using(is_published or public.is_team());
create policy reviews_team_write on public.reviews for all to authenticated using(public.is_team()) with check(public.is_team());
create policy settings_public_read on public.studio_settings for select to anon,authenticated using(true);
create policy settings_owner_write on public.studio_settings for all to authenticated using(public.is_owner()) with check(public.is_owner());
grant select on public.services,public.masters,public.master_services,public.portfolio,public.reviews,public.studio_settings to anon,authenticated;
grant select,insert,update,delete on public.services,public.masters,public.master_services,public.schedules,public.clients,public.bookings,public.portfolio,public.reviews to authenticated;
grant select,update on public.studio_settings to authenticated;
-- Execute this once after creating the first Supabase Auth account, replacing the UUID.
-- insert into public.profiles(id,role,display_name) values ('YOUR_AUTH_USER_UUID','owner','Владелец');
create or replace function public.submit_booking_request(p_service_id uuid,p_master_id uuid,p_date date,p_time time,p_client_name text,p_phone text) returns uuid language plpgsql security definer set search_path=public,extensions as $$
declare v_client uuid; v_master uuid; v_duration int; v_price numeric; v_id uuid; v_start timestamptz; v_end timestamptz; m record;
begin
 if p_date<(now() at time zone 'Asia/Bishkek')::date or p_client_name is null or length(trim(p_client_name))<2 or p_phone !~ '^\+?[0-9]{9,15}$' then raise exception 'INVALID_INPUT'; end if;
 select duration_minutes,price_kgs into v_duration,v_price from public.services where id=p_service_id and is_published;
 if v_duration is null then raise exception 'SERVICE_UNAVAILABLE'; end if;
 v_start:=(p_date+p_time) at time zone 'Asia/Bishkek'; v_end:=v_start+make_interval(mins=>v_duration);
 for m in select id from public.masters where is_active and (p_master_id is null or id=p_master_id) order by id loop
   perform pg_advisory_xact_lock(hashtextextended(m.id::text||p_date::text,0));
   if exists(select 1 from public.master_services where master_id=m.id) and not exists(select 1 from public.master_services where master_id=m.id and service_id=p_service_id) then continue;end if;
   if not exists(select 1 from public.get_available_slots(p_service_id,m.id,p_date) s where s.slot=p_time) then continue;end if;
   if not exists(select 1 from public.bookings b where b.master_id=m.id and b.status in ('new','confirmed','visited') and b.booked_slot && tstzrange(v_start,v_end,'[)')) then v_master:=m.id; exit; end if;
 end loop;
 if v_master is null then raise exception 'SLOT_TAKEN'; end if;
 insert into public.clients(name,phone) values(trim(p_client_name),p_phone) on conflict(phone) do update set name=excluded.name,updated_at=now() returning id into v_client;
 insert into public.bookings(client_id,client_name,phone,service_id,master_id,booking_date,booking_time,price_kgs,booked_slot,status)
 values(v_client,trim(p_client_name),p_phone,p_service_id,v_master,p_date,p_time,v_price,tstzrange(v_start,v_end,'[)'),'new') returning id into v_id;
 return v_id;
end $$;
revoke all on function public.submit_booking_request(uuid,uuid,date,time,text,text) from public;
grant execute on function public.submit_booking_request(uuid,uuid,date,time,text,text) to anon,authenticated;
create or replace function public.admin_create_booking(client_name text,phone text,service_id uuid,master_id uuid,booking_date date,booking_time time,status text default 'confirmed') returns uuid language plpgsql security definer set search_path=public,extensions as $$
declare v_client uuid;v_dur int;v_price numeric;v_id uuid;v_start timestamptz;v_end timestamptz;
begin
 if not public.is_team() then raise exception 'NOT_AUTHORIZED';end if;
 if master_id is null then raise exception 'MASTER_REQUIRED';end if;
 select duration_minutes,price_kgs into v_dur,v_price from public.services where id=admin_create_booking.service_id;if v_dur is null then raise exception 'SERVICE_NOT_FOUND';end if;
 v_start:=(booking_date+booking_time) at time zone 'Asia/Bishkek';v_end:=v_start+make_interval(mins=>v_dur);
 perform pg_advisory_xact_lock(hashtextextended(master_id::text||booking_date::text,0));
 if not exists(select 1 from public.get_available_slots(service_id,master_id,booking_date,null) s where s.slot=booking_time) then raise exception 'SLOT_TAKEN_OR_OUTSIDE_SCHEDULE';end if;
 insert into public.clients(name,phone) values(trim(client_name),phone) on conflict(phone) do update set name=excluded.name,updated_at=now() returning id into v_client;
 insert into public.bookings(client_id,client_name,phone,service_id,master_id,booking_date,booking_time,price_kgs,booked_slot,status) values(v_client,trim(client_name),phone,service_id,master_id,booking_date,booking_time,v_price,tstzrange(v_start,v_end,'[)'),status) returning id into v_id;return v_id;
end $$;
revoke all on function public.admin_create_booking(text,text,uuid,uuid,date,time,text) from public;
grant execute on function public.admin_create_booking(text,text,uuid,uuid,date,time,text) to authenticated;
-- A selected work shift supplies bookable intervals. Date-specific rows override weekly rows.
create or replace function public.get_available_slots(p_service_id uuid,p_master_id uuid,p_date date,p_ignore_booking uuid default null) returns table(slot time) language plpgsql stable security definer set search_path=public as $$
declare v_duration int;v_shift record;v_t time;v_end time;
begin
 if p_date<(now() at time zone 'Asia/Bishkek')::date then return;end if;
 select duration_minutes into v_duration from public.services where id=p_service_id and is_published;
 if v_duration is null then return;end if;
 if not exists(select 1 from public.masters where id=p_master_id and is_active) then return;end if;
 if exists(select 1 from public.master_services where master_id=p_master_id) and not exists(select 1 from public.master_services where master_id=p_master_id and service_id=p_service_id) then return;end if;
 select * into v_shift from public.schedules where master_id=p_master_id and work_date=p_date order by id limit 1;
 if not found then select * into v_shift from public.schedules where master_id=p_master_id and weekday=extract(dow from p_date)::int and work_date is null order by id limit 1;end if;
 if not found or coalesce(v_shift.is_day_off,false) or v_shift.starts_at is null or v_shift.ends_at is null then return;end if;
 v_t:=v_shift.starts_at;
 while v_t+make_interval(mins=>v_duration)<=v_shift.ends_at loop
   v_end:=v_t+make_interval(mins=>v_duration);
   if (v_shift.break_starts is null or v_end<=v_shift.break_starts or v_t>=v_shift.break_ends)
     and (p_date>(now() at time zone 'Asia/Bishkek')::date or v_t>(now() at time zone 'Asia/Bishkek')::time)
     and not exists(select 1 from public.bookings b where b.master_id=p_master_id and b.id is distinct from p_ignore_booking and b.status in ('new','confirmed','visited') and b.booked_slot && tstzrange((p_date+v_t) at time zone 'Asia/Bishkek',((p_date+v_t) at time zone 'Asia/Bishkek')+make_interval(mins=>v_duration),'[)'))
     and not exists(select 1 from public.schedule_blocks x where x.master_id=p_master_id and x.starts_at<(((p_date+v_t) at time zone 'Asia/Bishkek')+make_interval(mins=>v_duration)) and x.ends_at>((p_date+v_t) at time zone 'Asia/Bishkek'))
   then slot:=v_t;return next;end if;
   v_t:=v_t+interval '30 minutes';
 end loop;
end $$;
revoke all on function public.get_available_slots(uuid,uuid,date,uuid) from public;
grant execute on function public.get_available_slots(uuid,uuid,date,uuid) to anon,authenticated;
create or replace function public.admin_update_booking(p_id uuid,p_client_name text,p_phone text,p_service_id uuid,p_master_id uuid,p_date date,p_time time,p_status text) returns void language plpgsql security definer set search_path=public,extensions as $$
declare v_duration int;v_price numeric;v_start timestamptz;v_end timestamptz;v_client uuid;v_old public.bookings%rowtype;
begin
 if not public.is_team() then raise exception 'NOT_AUTHORIZED';end if;
 if p_master_id is null then raise exception 'MASTER_REQUIRED';end if;
 select * into v_old from public.bookings where id=p_id for update;
 if not found then raise exception 'BOOKING_NOT_FOUND';end if;
 select duration_minutes,price_kgs into v_duration,v_price from public.services where id=p_service_id;if v_duration is null then raise exception 'SERVICE_NOT_FOUND';end if;
 if p_master_id is not null then perform pg_advisory_xact_lock(hashtextextended(p_master_id::text||p_date::text,0));end if;
 v_start:=(p_date+p_time) at time zone 'Asia/Bishkek';v_end:=v_start+make_interval(mins=>v_duration);
 if p_status in ('new','confirmed','visited') and (v_old.booking_date<>p_date or v_old.booking_time<>p_time or v_old.master_id is distinct from p_master_id or v_old.service_id<>p_service_id) and not exists(select 1 from public.get_available_slots(p_service_id,p_master_id,p_date,p_id) s where s.slot=p_time) then raise exception 'SLOT_TAKEN_OR_OUTSIDE_SCHEDULE';end if;
 insert into public.clients(name,phone) values(trim(p_client_name),p_phone) on conflict(phone) do update set name=excluded.name,updated_at=now() returning id into v_client;
 update public.bookings set client_id=v_client,client_name=trim(p_client_name),phone=p_phone,service_id=p_service_id,master_id=p_master_id,booking_date=p_date,booking_time=p_time,price_kgs=v_price,booked_slot=tstzrange(v_start,v_end,'[)'),status=p_status,updated_at=now() where id=p_id;
end $$;
revoke all on function public.admin_update_booking(uuid,text,text,uuid,uuid,date,time,text) from public;
grant execute on function public.admin_update_booking(uuid,text,text,uuid,uuid,date,time,text) to authenticated;
create or replace function public.bump_updated_at() returns trigger language plpgsql as $$ begin new.updated_at=now();return new;end $$;
create trigger services_updated before update on public.services for each row execute function public.bump_updated_at();
create trigger masters_updated before update on public.masters for each row execute function public.bump_updated_at();
create trigger clients_updated before update on public.clients for each row execute function public.bump_updated_at();
create or replace function public.sync_client_stats() returns trigger language plpgsql security definer set search_path=public as $$
begin
 if tg_op='DELETE' then update public.clients set booking_count=(select count(*) from public.bookings where client_id=old.client_id),last_visit=(select max(booking_date) from public.bookings where client_id=old.client_id and status='completed') where id=old.client_id;return old;end if;
 update public.clients set booking_count=(select count(*) from public.bookings where client_id=new.client_id),last_visit=(select max(booking_date) from public.bookings where client_id=new.client_id and status='completed') where id=new.client_id;return new;
end $$;
create trigger bookings_client_stats after insert or update or delete on public.bookings for each row execute function public.sync_client_stats();
-- Create a public read-only media bucket. Upload/delete policies require a team profile.
insert into storage.buckets(id,name,public) values('nailsday-media','nailsday-media',true) on conflict(id) do nothing;
create policy nailsday_media_public_read on storage.objects for select to anon,authenticated using(bucket_id='nailsday-media');
create policy nailsday_media_team_write on storage.objects for insert to authenticated with check(bucket_id='nailsday-media' and public.is_team());
create policy nailsday_media_team_update on storage.objects for update to authenticated using(bucket_id='nailsday-media' and public.is_team()) with check(bucket_id='nailsday-media' and public.is_team());
create policy nailsday_media_team_delete on storage.objects for delete to authenticated using(bucket_id='nailsday-media' and public.is_team());
