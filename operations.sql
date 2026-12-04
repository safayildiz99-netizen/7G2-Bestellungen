-- Additive upgrade for existing Ultra Advanced databases. No historical records removed.
alter table public.basar_orders add column if not exists note text not null default '', add column if not exists kitchen jsonb not null default '{}';
alter table public.basar_shifts add column if not exists register_no integer, add column if not exists denomination jsonb;
alter table public.basar_staff add column if not exists rights_until timestamptz;
alter table public.basar_docs add column if not exists document_no text, add column if not exists voided_at timestamptz, add column if not exists related_id bigint references public.basar_docs(id);
create unique index if not exists basar_doc_no_unique on public.basar_docs(document_no) where document_no is not null;
create unique index if not exists basar_one_register_open on public.basar_shifts(register_no) where closed is null and register_no is not null;
create table if not exists public.basar_cash_moves(id uuid primary key default gen_random_uuid(), shift_id uuid not null references public.basar_shifts(id),staff uuid not null,amount integer not null check(amount<>0),reason text not null,created timestamptz not null default now());
create table if not exists public.basar_sessions(id uuid primary key,staff uuid not null references public.basar_staff(id),label text not null default '',last_seen timestamptz not null default now(),blocked boolean not null default false);
alter table public.basar_cash_moves enable row level security;
alter table public.basar_sessions enable row level security;
revoke all on public.basar_cash_moves,public.basar_sessions from public,anon,authenticated;
grant select,insert,update,delete on public.basar_cash_moves,public.basar_sessions to service_role;
create or replace function public.basar_kitchen_v4(p_no integer,p_line integer,p_action text) returns jsonb language plpgsql security invoker set search_path='' as $$
declare o public.basar_orders%rowtype; i integer; q integer; r integer; d integer; k jsonb; allready boolean:=true; allpicked boolean:=true; begin
select * into o from public.basar_orders where no=p_no for update;
if not found or o.test or o.archived or o.status in ('Storniert','Abgeholt') or p_line<0 or p_line>=jsonb_array_length(o.items) then raise exception 'Bestellung nicht verfügbar';end if;
k:=o.kitchen;q:=(o.items->p_line->>'qty')::integer;r:=coalesce((k->p_line::text->>'ready')::integer,case when o.status='Abholbereit' then q else 0 end);d:=coalesce((k->p_line::text->>'picked')::integer,0);
if p_action='ready' and r<q then r:=r+1;elsif p_action='pick' and o.paid and d<r then d:=d+1;else raise exception 'Schritt nicht möglich';end if;
k:=jsonb_set(k,array[p_line::text],jsonb_build_object('ready',r,'picked',d),true);
for i in 0..jsonb_array_length(o.items)-1 loop q:=(o.items->i->>'qty')::integer;allready:=allready and coalesce((k->i::text->>'ready')::integer,case when o.status='Abholbereit' then q else 0 end)>=q;allpicked:=allpicked and coalesce((k->i::text->>'picked')::integer,0)>=q;end loop;
update public.basar_orders set kitchen=k,status=case when allpicked then 'Abgeholt' when allready then 'Abholbereit' else 'In Vorbereitung' end where no=p_no;return k;end;$$;
create or replace function public.basar_note_order_v4(p_name text,p_items jsonb,p_request uuid,p_pickup timestamptz,p_note text) returns jsonb language plpgsql security invoker set search_path='' as $$
declare r jsonb; c jsonb; existing integer; begin
perform pg_advisory_xact_lock(752671); select no into existing from public.basar_orders where tracking=p_request;if found then return public.basar_order_with_pickup_v3(p_name,p_items,p_request,p_pickup);end if;
select config into c from public.basar_settings where id=1;
if coalesce((c->>'maxOpen')::integer,0)>0 and (select count(*) from public.basar_orders where not test and not archived and status in ('Neu','In Vorbereitung'))>= (c->>'maxOpen')::integer then raise exception 'Zu viele offene Bestellungen – bitte später erneut versuchen';end if;
r:=public.basar_order_with_pickup_v3(p_name,p_items,p_request,p_pickup);update public.basar_orders set note=left(coalesce(p_note,''),500) where tracking=p_request;return r;end;$$;
create or replace function public.basar_move_v4(p_staff uuid,p_amount integer,p_reason text,p_id uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare s public.basar_shifts%rowtype; m public.basar_cash_moves%rowtype;begin
select * into s from public.basar_shifts where staff=p_staff and closed is null for update;if not found then raise exception 'Kasse zuerst öffnen';end if;
if p_amount=0 or abs(p_amount::bigint)>10000000 or length(trim(coalesce(p_reason,''))) not between 1 and 200 then raise exception 'Ungültige Kassenbewegung';end if;
select * into m from public.basar_cash_moves where id=p_id;if found then if m.staff<>p_staff or m.amount<>p_amount then raise exception 'Anfrage bereits verwendet';end if;return to_jsonb(m);end if;
insert into public.basar_cash_moves(id,shift_id,staff,amount,reason) values(p_id,s.id,p_staff,p_amount,p_reason) returning * into m;return to_jsonb(m);end;$$;
create or replace function public.basar_shift_v4(p_staff uuid,p_count integer,p_denom jsonb) returns jsonb language plpgsql security invoker set search_path='' as $$
declare s public.basar_shifts%rowtype; v integer;begin
select * into s from public.basar_shifts where staff=p_staff and closed is null for update;if not found then raise exception 'Keine offene Kasse';end if;
select s.opening+coalesce(sum(amount),0)::integer into v from public.basar_payments where staff=p_staff and method='cash' and not test and created>=s.opened;
v:=v+(select coalesce(sum(amount),0)::integer from public.basar_cash_moves where shift_id=s.id);
if p_count is not null then if p_count<0 then raise exception 'Ungültiger Bargeldbestand';end if;update public.basar_shifts set expected=v,counted=p_count,denomination=p_denom,closed=now() where id=s.id returning * into s;else s.expected:=v;end if;return to_jsonb(s);end;$$;
-- Serialize cash booking with closing a shift (also protects existing payment RPC).
create or replace function public.basar_lock_cash_shift_v4() returns trigger language plpgsql security invoker set search_path='' as $$ begin if new.method='cash' and not new.test then perform 1 from public.basar_shifts where staff=new.staff and closed is null for update;if not found then raise exception 'Kasse zuerst öffnen';end if;end if;return new;end;$$;
drop trigger if exists basar_cash_shift_lock_v4 on public.basar_payments;
create trigger basar_cash_shift_lock_v4 before insert on public.basar_payments for each row execute function public.basar_lock_cash_shift_v4();
create or replace function public.basar_free_item_v4(p_no integer,p_name text,p_price integer,p_qty integer,p_staff uuid,p_request uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare o public.basar_orders%rowtype; item jsonb;begin
if length(trim(coalesce(p_name,''))) not between 1 and 100 or p_price<0 or p_price>100000 or p_qty<1 or p_qty>100 then raise exception 'Artikel ungültig';end if;
if coalesce((select (config->>'emergency')::boolean from public.basar_settings where id=1),false) then raise exception 'Notfallstopp';end if;
perform pg_advisory_xact_lock(752671);item:=jsonb_build_object('id',null,'name',p_name,'price',p_price,'qty',p_qty,'cost',null,'sauce','');
if p_no is null then select * into o from public.basar_orders where tracking=p_request;if not found then insert into public.basar_orders(customer,items,total,operator,source,tracking) values('Vor Ort',jsonb_build_array(item),p_price*p_qty,p_staff,'pos',p_request) returning * into o;end if;
else raise exception 'Freie Artikel nur als neuer Bon';end if;return jsonb_build_object('no',o.no,'total',o.total);end;$$;
revoke all on function public.basar_kitchen_v4(integer,integer,text),public.basar_note_order_v4(text,jsonb,uuid,timestamptz,text),public.basar_move_v4(uuid,integer,text,uuid),public.basar_shift_v4(uuid,integer,jsonb),public.basar_lock_cash_shift_v4(),public.basar_free_item_v4(integer,text,integer,integer,uuid,uuid) from public,anon,authenticated;
grant execute on function public.basar_kitchen_v4(integer,integer,text),public.basar_note_order_v4(text,jsonb,uuid,timestamptz,text),public.basar_move_v4(uuid,integer,text,uuid),public.basar_shift_v4(uuid,integer,jsonb),public.basar_lock_cash_shift_v4(),public.basar_free_item_v4(integer,text,integer,integer,uuid,uuid) to service_role;
notify pgrst,'reload schema';
create or replace function public.basar_doc_change_v4(p_id bigint,p_staff uuid,p_mode text,p_no text,p_lines jsonb,p_total integer) returns jsonb language plpgsql security invoker set search_path='' as $$
declare d public.basar_docs%rowtype; r public.basar_docs%rowtype;begin
select * into d from public.basar_docs where id=p_id for update;if not found or d.voided_at is not null then raise exception 'Dokument nicht verfügbar';end if;
if p_mode='void' then if d.kind<>'Rechnung' then raise exception 'Nur Rechnungen stornieren';end if;update public.basar_docs set voided_at=now() where id=d.id returning * into r;return to_jsonb(r);end if;
if p_mode='convert' then if d.kind<>'Angebot' or exists(select 1 from public.basar_docs where related_id=d.id and kind='Rechnung') then raise exception 'Angebot bereits umgewandelt oder ungültig';end if;p_lines:=d.lines;p_total:=d.total;
elsif p_mode='correct' then if d.kind<>'Rechnung' then raise exception 'Nur Rechnungen korrigieren';end if;update public.basar_docs set voided_at=now() where id=d.id;
else raise exception 'Aktion ungültig';end if;
insert into public.basar_docs(kind,customer,lines,total,style,staff,document_no,related_id) values('Rechnung',d.customer,p_lines,p_total,d.style,p_staff,p_no,d.id) returning * into r;return to_jsonb(r);end;$$;
revoke all on function public.basar_doc_change_v4(bigint,uuid,text,text,jsonb,integer) from public,anon,authenticated;
grant execute on function public.basar_doc_change_v4(bigint,uuid,text,text,jsonb,integer) to service_role;
notify pgrst,'reload schema';
