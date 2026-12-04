-- Custom permission roles, scoped restore and item-level notes.
create table if not exists public.basar_custom_roles(id uuid primary key default gen_random_uuid(),name text not null unique,permissions text[] not null default '{}',created timestamptz not null default now());
alter table public.basar_custom_roles enable row level security;
revoke all on public.basar_custom_roles from public,anon,authenticated;
grant select,insert,update,delete on public.basar_custom_roles to service_role;
alter table public.basar_staff add column if not exists custom_role_id uuid references public.basar_custom_roles(id);
create or replace function public.basar_note_order_v4(p_name text,p_items jsonb,p_request uuid,p_pickup timestamptz,p_note text) returns jsonb language plpgsql security invoker set search_path='' as $$
declare r jsonb; c jsonb; existing integer; begin
perform pg_advisory_xact_lock(752671); select no into existing from public.basar_orders where tracking=p_request;if found then return public.basar_order_with_pickup_v3(p_name,p_items,p_request,p_pickup);end if;
select config into c from public.basar_settings where id=1;
if coalesce((c->>'maxOpen')::integer,0)>0 and (select count(*) from public.basar_orders where not test and not archived and status in ('Neu','In Vorbereitung'))>= (c->>'maxOpen')::integer then raise exception 'Zu viele offene Bestellungen – bitte später erneut versuchen';end if;
r:=public.basar_order_with_pickup_v3(p_name,p_items,p_request,p_pickup);
update public.basar_orders o set note=left(coalesce(p_note,''),500),items=(select jsonb_agg(j.value||jsonb_build_object('note',left(coalesce(p_items->((j.ord-1)::integer)->>'note',''),160)) order by j.ord) from jsonb_array_elements(o.items) with ordinality as j(value,ord)) where tracking=p_request;
return r;end;$$;
create or replace function public.basar_merge_v3(p_target integer,p_source integer) returns void language plpgsql security invoker set search_path='' as $$
declare a public.basar_orders%rowtype; b public.basar_orders%rowtype; n text;begin
if p_target=p_source then raise exception 'Zwei verschiedene Bons wählen';end if;
perform 1 from public.basar_orders where no in(p_target,p_source) order by no for update;
select * into a from public.basar_orders where no=p_target;select * into b from public.basar_orders where no=p_source;
if a.no is null or b.no is null or a.test<>b.test or a.status<>'Neu' or b.status<>'Neu' or a.paid or b.paid or a.archived or b.archived or a.discount<>0 or b.discount<>0 or a.tip<>0 or b.tip<>0 or a.pickup_at is not null or b.pickup_at is not null or exists(select 1 from public.basar_payments where order_no in(p_target,p_source)) then raise exception 'Nur neue, unbezahlte Bons ohne Rabatt, Trinkgeld oder Abholzeit können zusammengeführt werden'; end if;
n:=concat_ws(E'\n',nullif(a.note,''),nullif(b.note,''));if length(n)>500 then raise exception 'Bestellbemerkungen sind zusammen zu lang';end if;
update public.basar_orders set items=a.items||b.items,total=a.total+b.total,note=n where no=a.no;
update public.basar_orders set status='Storniert',merged_into=a.no where no=b.no;
end;$$;
-- Only restore product master data and non-operational design settings from a trusted internal snapshot.
-- Never restore stock, order numbers, payments, auth, role assignments, or order history in place.
create or replace function public.basar_restore_master_v4(p_day date,p_scope text) returns jsonb language plpgsql security invoker set search_path='' as $$
declare b jsonb; old_cfg jsonb; restored_cfg jsonb; x jsonb; n integer:=0; c integer; begin
perform pg_advisory_xact_lock(752671);
select data into b from public.basar_backups where day=p_day;if not found then raise exception 'Sicherung fehlt';end if;
perform 1 from public.basar_settings where id=1 and paused for update;if not found then raise exception 'Bestellannahme zuerst pausieren';end if;
if exists(select 1 from public.basar_orders where not test and not archived and status in ('Neu','In Vorbereitung','Abholbereit')) then raise exception 'Offene Bestellungen zuerst abschließen';end if;
if p_scope='products' then
 for x in select value from jsonb_array_elements(coalesce(b->'products','[]'::jsonb)) loop
  update public.basar_products set name=x->>'name',price=(x->>'price')::integer,cost=coalesce((x->>'cost')::integer,0),sauce=coalesce((x->>'sauce')::boolean,false),ingredients=coalesce(x->>'ingredients',''),allergens=coalesce(x->>'allergens',''),pic=coalesce((x->>'pic')::integer,-1),image=x->>'image',bestseller=coalesce((x->>'bestseller')::boolean,false) where id=(x->>'id')::integer;
  get diagnostics c=row_count;n:=n+c;
 end loop;
elsif p_scope='design' then
 select config into old_cfg from public.basar_settings where id=1;
 select coalesce(b->'settings'->0->'config','{}'::jsonb) into restored_cfg;
 update public.basar_settings set theme=coalesce((b->'settings'->0->>'theme')::integer,theme),config=old_cfg||jsonb_strip_nulls(jsonb_build_object('color',restored_cfg->'color','bg',restored_cfg->'bg','snow',restored_cfg->'snow','music',restored_cfg->'music','welcome',restored_cfg->'welcome','welcomeEN',restored_cfg->'welcomeEN')) where id=1;n:=1;
else raise exception 'Bereich ungültig';end if;
return jsonb_build_object('restored',n,'scope',p_scope);end;$$;
revoke all on function public.basar_restore_master_v4(date,text) from public,anon,authenticated;
grant execute on function public.basar_restore_master_v4(date,text) to service_role;
notify pgrst,'reload schema';
