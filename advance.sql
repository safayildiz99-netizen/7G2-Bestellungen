begin;
alter table public.basar_products add column if not exists bestseller boolean not null default false;
alter table public.basar_staff add column if not exists ui_config jsonb not null default '{}'::jsonb;
alter table public.basar_orders add column if not exists merged_into integer references public.basar_orders(no), add column if not exists pickup_at timestamptz, add column if not exists archived boolean not null default false;
create table if not exists public.basar_team_records(id uuid primary key default gen_random_uuid(),kind text not null check(kind in ('schedule','time','task','chat','template','combo','feedback','history')),author uuid, payload jsonb not null default '{}',created timestamptz not null default now());
create table if not exists public.basar_login_limits(key text primary key,window_start timestamptz not null default now(),attempts integer not null default 0);
alter table public.basar_team_records enable row level security;
alter table public.basar_login_limits enable row level security;
revoke all on public.basar_team_records,public.basar_login_limits from public,anon,authenticated;
grant select,insert,update,delete on public.basar_team_records,public.basar_login_limits to service_role;
create or replace function public.basar_login_attempt_v3(p_key text) returns boolean language plpgsql security invoker set search_path='' as $$
declare n integer; begin
insert into public.basar_login_limits(key,attempts) values(p_key,1) on conflict(key) do update set attempts=case when public.basar_login_limits.window_start<now()-interval '10 minutes' then 1 else public.basar_login_limits.attempts+1 end,window_start=case when public.basar_login_limits.window_start<now()-interval '10 minutes' then now() else public.basar_login_limits.window_start end returning attempts into n; return n<=12;end;$$;
create or replace function public.basar_merge_v3(p_target integer,p_source integer) returns void language plpgsql security invoker set search_path='' as $$
declare a public.basar_orders%rowtype; b public.basar_orders%rowtype; begin
if p_target=p_source then raise exception 'Zwei verschiedene Bons wählen';end if;
perform 1 from public.basar_orders where no in(p_target,p_source) order by no for update;
select * into a from public.basar_orders where no=p_target;select * into b from public.basar_orders where no=p_source;
if a.no is null or b.no is null or a.test<>b.test or a.status<>'Neu' or b.status<>'Neu' or a.paid or b.paid or a.archived or b.archived or a.discount<>0 or b.discount<>0 or a.tip<>0 or b.tip<>0 or a.pickup_at is not null or b.pickup_at is not null or exists(select 1 from public.basar_payments where order_no in(p_target,p_source)) then raise exception 'Nur neue, unbezahlte Bons ohne Rabatt, Trinkgeld oder Abholzeit können zusammengeführt werden'; end if;
update public.basar_orders set items=a.items||b.items,total=a.total+b.total where no=a.no;
update public.basar_orders set status='Storniert',merged_into=a.no where no=b.no;
end;$$;
revoke all on function public.basar_login_attempt_v3(text),public.basar_merge_v3(integer,integer) from public,anon,authenticated;
grant execute on function public.basar_login_attempt_v3(text),public.basar_merge_v3(integer,integer) to service_role;
notify pgrst,'reload schema';
commit;
-- Additional safeguards and opt-in native Auth MFA.
begin;
alter table public.basar_staff add column if not exists mfa_required boolean not null default false;
create unique index if not exists basar_one_feedback_per_order on public.basar_team_records ((payload->>'no')) where kind='feedback';
create unique index if not exists basar_one_work_timer on public.basar_team_records(author) where kind='time' and (payload->>'end') is null;
create or replace function public.basar_order_with_pickup_v3(p_name text,p_items jsonb,p_request uuid,p_pickup timestamptz) returns jsonb language plpgsql security invoker set search_path='' as $$
declare o public.basar_orders%rowtype; r jsonb; begin
perform pg_advisory_xact_lock(752671);
select * into o from public.basar_orders where tracking=p_request;
if found then return jsonb_build_object('no',o.no,'tracking',o.tracking,'total',o.total);end if;
if p_pickup is not null and (p_pickup<now()+interval '1 minute' or p_pickup>now()+interval '1 day') then raise exception 'Abholzeit: zwischen jetzt und morgen';end if;
r:=public.basar_create_v2(p_name,p_items,null,false,p_request);
if p_pickup is not null then update public.basar_orders set pickup_at=p_pickup where tracking=p_request;end if;
return r;end;$$;
revoke all on function public.basar_order_with_pickup_v3(text,jsonb,uuid,timestamptz) from public,anon,authenticated;
grant execute on function public.basar_order_with_pickup_v3(text,jsonb,uuid,timestamptz) to service_role;
notify pgrst,'reload schema';
commit;
