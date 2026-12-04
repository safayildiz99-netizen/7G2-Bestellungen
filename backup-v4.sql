create or replace function public.basar_snapshot_v3() returns void language sql security invoker set search_path='' as $$
insert into public.basar_backups(day,data) values ((now() at time zone 'Europe/Berlin')::date,jsonb_build_object(
'products',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_products t),
'settings',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_settings t),
'staff',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_staff t),
'orders',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_orders t),
'payments',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_payments t),
'shifts',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_shifts t),
'expenses',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_expenses t),
'audit',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_audit t),
'docs',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_docs t),
'prizes',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_prizes t),
'team_records',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_team_records t),
'cash_moves',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_cash_moves t),
'custom_roles',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from public.basar_custom_roles t)
)) on conflict(day) do nothing;
$$;
revoke all on function public.basar_snapshot_v3() from public,anon,authenticated;
grant execute on function public.basar_snapshot_v3() to service_role;

notify pgrst,'reload schema';
