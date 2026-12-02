begin;
alter table public.basar_products add column if not exists cost integer not null default 0 check(cost>=0), add column if not exists stock integer check(stock>=0), add column if not exists image text, add column if not exists ingredients text not null default '', add column if not exists allergens text not null default '';
alter table public.basar_settings add column if not exists config jsonb not null default '{}'::jsonb;
alter table public.basar_staff add column if not exists last_seen timestamptz, add column if not exists revoked_at timestamptz;
alter table public.basar_orders add column if not exists discount integer not null default 0, add column if not exists tip integer not null default 0, add column if not exists test boolean not null default false, add column if not exists operator uuid, add column if not exists source text not null default 'online';
create table if not exists public.basar_payments(id uuid primary key default gen_random_uuid(), order_no integer not null references public.basar_orders(no), amount integer not null check(amount<>0), method text not null check(method in ('cash','card')), staff uuid not null, created timestamptz not null default now(), test boolean not null default false, request_id uuid unique not null);
create table if not exists public.basar_shifts(id uuid primary key default gen_random_uuid(), staff uuid not null, opened timestamptz not null default now(), opening integer not null check(opening>=0), closed timestamptz, counted integer, expected integer);
create unique index if not exists basar_one_shift on public.basar_shifts(staff) where closed is null;
create table if not exists public.basar_expenses(id uuid primary key default gen_random_uuid(), title text not null, amount integer not null check(amount>0), staff uuid not null, created timestamptz not null default now());
create table if not exists public.basar_audit(id bigint generated always as identity primary key, staff uuid not null, action text not null, detail text not null default '', created timestamptz not null default now());
create table if not exists public.basar_docs(id bigint generated always as identity primary key, kind text not null check(kind in ('Rechnung','Angebot')), customer text not null, lines jsonb not null, total integer not null, style jsonb not null default '{}', staff uuid not null, created timestamptz not null default now());
create table if not exists public.basar_prizes(id bigint generated always as identity primary key, name text not null, stock integer not null check(stock>=0));
create table if not exists public.basar_backups(day date primary key, data jsonb not null, created timestamptz not null default now());
DO $$ declare t text; begin foreach t in array array['basar_payments','basar_shifts','basar_expenses','basar_audit','basar_docs','basar_prizes','basar_backups'] loop execute format('alter table public.%I enable row level security',t);execute format('revoke all on public.%I from anon, authenticated',t);execute format('grant select,insert,update,delete on public.%I to service_role',t);end loop; end $$;
grant usage,select on sequence public.basar_audit_id_seq,public.basar_docs_id_seq,public.basar_prizes_id_seq to service_role;
-- Existing paid orders become historical ledger entries only once.
insert into public.basar_payments(order_no,amount,method,staff,created,test,request_id)
select no,total,'cash',coalesce(operator,'00000000-0000-0000-0000-000000000000'::uuid),coalesce(paid_at,created),false,gen_random_uuid() from public.basar_orders o where paid and total>0 and not exists(select 1 from public.basar_payments p where p.order_no=o.no);
-- Historical payment method is unknown; historical cash entries are excluded from shift calculations by the zero staff ID.
create or replace function public.basar_create_v2(p_name text,p_items jsonb,p_staff uuid,p_test boolean,p_request uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare x jsonb; p public.basar_products%rowtype; q integer; s text; total_c integer:=0; units integer:=0; result_items jsonb:='[]'; o public.basar_orders%rowtype; cfg jsonb; paused_flag boolean; v_local_time text;
begin
perform pg_advisory_xact_lock(752671);
select * into o from public.basar_orders where tracking=p_request;
if found then return jsonb_build_object('no',o.no,'tracking',o.tracking,'total',o.total); end if;
select paused,config into paused_flag,cfg from public.basar_settings where id=1;
if coalesce((cfg->>'emergency')::boolean,false) then raise exception 'Notfallstopp aktiv'; end if;
v_local_time:=to_char(now() at time zone 'Europe/Berlin','HH24:MI');
if p_staff is null and (paused_flag or coalesce((cfg->>'maintenance')::boolean,false) or coalesce((cfg->>'closed')::boolean,false) or (coalesce((cfg->>'hoursEnabled')::boolean,false) and not(v_local_time>=coalesce(cfg->>'open','00:00') and v_local_time<coalesce(cfg->>'close','23:59')))) then raise exception 'Bestellannahme geschlossen'; end if;
if p_name is null or length(trim(p_name)) not between 1 and 60 or jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) not between 1 and 50 then raise exception 'Ungültige Bestellung'; end if;
for x in select value from jsonb_array_elements(p_items) loop
q:=(x->>'qty')::integer; s:=coalesce(x->>'sauce','');
select * into p from public.basar_products where id=(x->>'id')::integer and active for update;
if not found or q is null or q<1 or q>100 or (p.sauce and s not in ('Käsesoße','Scharfe Soße','Guacamole','Tomatensoße')) or (not p.sauce and s<>'') then raise exception 'Ungültiger Artikel'; end if;
units:=units+q; if units>(case when p_staff is null then greatest(1,least(100,coalesce((cfg->>'maxQty')::integer,20))) else 100 end) then raise exception 'Zu viele Artikel'; end if;
if p.stock is not null and p.stock<q then raise exception 'Artikel ausverkauft'; end if;
if not p_test and p.stock is not null then update public.basar_products set stock=stock-q where id=p.id; end if;
total_c:=total_c+p.price*q; result_items:=result_items||jsonb_build_array(jsonb_build_object('id',p.id,'name',p.name,'price',p.price,'cost',p.cost,'qty',q,'sauce',s));
end loop;
insert into public.basar_orders(customer,items,total,operator,test,source,tracking) values(trim(p_name),result_items,total_c,p_staff,p_test,case when p_staff is null then 'online' else 'pos' end,p_request) returning * into o;
return jsonb_build_object('no',o.no,'tracking',o.tracking,'total',o.total);
end; $$;
create unique index if not exists basar_tracking_unique on public.basar_orders(tracking);
create or replace function public.basar_payment_v2(p_no integer,p_amount integer,p_method text,p_staff uuid,p_request uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare o public.basar_orders%rowtype; net integer; available integer; due integer; old public.basar_payments%rowtype;
begin
select * into o from public.basar_orders where no=p_no for update; if not found or o.status='Storniert' then raise exception 'Bestellung nicht verfügbar'; end if;
select * into old from public.basar_payments where request_id=p_request;
if found then if old.order_no<>p_no or old.staff<>p_staff then raise exception 'Anfrage bereits verwendet'; end if; return jsonb_build_object('ok',true);end if;
select coalesce(sum(amount),0),coalesce(sum(amount) filter(where method=p_method),0) into net,available from public.basar_payments where order_no=p_no;
due:=o.total-o.discount+o.tip;
if p_amount=0 or p_method not in ('cash','card') or (p_amount>0 and p_amount>due-net) or (p_amount<0 and -p_amount>available) then raise exception 'Zahlbetrag ungültig';end if;
if p_method='cash' and not o.test and not exists(select 1 from public.basar_shifts where staff=p_staff and closed is null) then raise exception 'Kasse zuerst öffnen';end if;
insert into public.basar_payments(order_no,amount,method,staff,test,request_id) values(p_no,p_amount,p_method,p_staff,o.test,p_request);
net:=net+p_amount;
update public.basar_orders set paid=net>=due,paid_at=case when net>=due then coalesce(paid_at,now()) else null end,operator=p_staff where no=p_no;
return jsonb_build_object('ok',true,'remaining',due-net);
end; $$;
create or replace function public.basar_adjust_v2(p_no integer,p_discount integer,p_tip integer) returns void language plpgsql security invoker set search_path='' as $$
declare o public.basar_orders%rowtype;
begin select * into o from public.basar_orders where no=p_no for update; if not found or o.status in ('Storniert','Abgeholt') or o.paid or exists(select 1 from public.basar_payments where order_no=p_no) or p_discount<0 or p_discount>o.total or p_tip<0 or p_tip>100000 then raise exception 'Änderung nicht zulässig';end if;
update public.basar_orders set discount=p_discount,tip=p_tip where no=p_no; end; $$;
create or replace function public.basar_next_v2(p_next integer) returns void language plpgsql security invoker set search_path='' as $$ begin perform pg_advisory_xact_lock(752671); if p_next<=coalesce((select max(no) from public.basar_orders),0) or p_next>100000000 or p_next<1 then raise exception 'Nummer muss höher als bisherige Nummern sein';end if; perform setval('public.basar_orders_no_seq',p_next,false);end; $$;
revoke all on function public.basar_create_v2(text,jsonb,uuid,boolean,uuid),public.basar_payment_v2(integer,integer,text,uuid,uuid),public.basar_adjust_v2(integer,integer,integer),public.basar_next_v2(integer) from public,anon,authenticated;
grant execute on function public.basar_create_v2(text,jsonb,uuid,boolean,uuid),public.basar_payment_v2(integer,integer,text,uuid,uuid),public.basar_adjust_v2(integer,integer,integer),public.basar_next_v2(integer) to service_role;
grant update on sequence public.basar_orders_no_seq to service_role;
commit;
