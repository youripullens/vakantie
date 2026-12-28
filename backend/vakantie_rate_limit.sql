-- Migration applied on 2026-12-28; documentation only.
begin;
create table vakantie_app.rate_limits (
  window_start timestamptz not null,
  scope text not null,
  hits integer not null check (hits between 0 and 300),
  primary key (window_start, scope),
  check (scope = 'global' or scope ~ '^[0-9a-f]{64}$')
);
alter table vakantie_app.rate_limits enable row level security;
revoke all on vakantie_app.rate_limits from public, anon, authenticated;
grant select,insert,update,delete on vakantie_app.rate_limits to service_role;
create function public.vakantie_rate_limit(p_client text)
returns boolean language plpgsql security invoker set search_path = '' as $rate$
declare
  bucket timestamptz := date_trunc('minute',clock_timestamp());
  global_hits integer;
  client_hits integer;
begin
  if p_client is null or p_client !~ '^[0-9a-f]{64}$' then
    raise exception 'Ongeldige aanvraag' using errcode='22023';
  end if;
  insert into vakantie_app.rate_limits(window_start,scope,hits)
    values(bucket,'global',0) on conflict do nothing;
  select hits into global_hits from vakantie_app.rate_limits
    where window_start=bucket and scope='global' for update;
  if global_hits>=300 then return false; end if;
  -- The global-row lock prevents concurrent requests from bypassing either ceiling.
  insert into vakantie_app.rate_limits as r(window_start,scope,hits)
    values(bucket,p_client,1)
    on conflict(window_start,scope) do update set hits=r.hits+1
    where r.hits<60
    returning hits into client_hits;
  if client_hits is null then return false; end if;
  update vakantie_app.rate_limits set hits=hits+1
    where window_start=bucket and scope='global';
  if global_hits=0 then
    delete from vakantie_app.rate_limits where window_start < bucket-interval '10 minutes';
  end if;
  return true;
end;
$rate$;
revoke all on function public.vakantie_rate_limit(text) from public, anon, authenticated;
grant execute on function public.vakantie_rate_limit(text) to service_role;
notify pgrst, 'reload schema';
commit;
