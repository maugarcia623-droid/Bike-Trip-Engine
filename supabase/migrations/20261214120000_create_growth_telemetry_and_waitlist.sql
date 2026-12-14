-- Unified privacy-friendly growth telemetry (`app_events`) and Web-to-iOS launch waitlist (`launch_waitlist`).
-- Both tables are write-only via SECURITY DEFINER RPCs; direct table reads/writes from anon/authenticated are revoked.

create table if not exists public.app_events (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  session_id text not null,
  platform text not null,
  event_name text not null,
  locale text not null default 'en',
  path text,
  ref_code text,
  utm_source text,
  utm_campaign text,
  props jsonb not null default '{}'::jsonb,
  user_id uuid references auth.users(id) on delete set null,
  constraint app_events_session_len check (char_length(session_id) between 8 and 64),
  constraint app_events_platform_check check (platform in ('web', 'ios')),
  constraint app_events_name_format check (event_name ~ '^[a-z0-9_]{2,64}$'),
  constraint app_events_locale_check check (locale in ('en', 'fr')),
  constraint app_events_path_len check (path is null or char_length(path) <= 200),
  constraint app_events_ref_format check (ref_code is null or ref_code ~ '^[a-z0-9_-]{1,64}$'),
  constraint app_events_utm_source_len check (utm_source is null or char_length(utm_source) <= 64),
  constraint app_events_utm_campaign_len check (utm_campaign is null or char_length(utm_campaign) <= 64),
  constraint app_events_props_size check (pg_column_size(props) <= 4096)
);

create index if not exists idx_app_events_created_at
  on public.app_events (created_at desc);

create index if not exists idx_app_events_name_created_at
  on public.app_events (event_name, created_at desc);

create index if not exists idx_app_events_ref_code
  on public.app_events (ref_code, created_at desc)
  where ref_code is not null;

alter table public.app_events enable row level security;

revoke all on table public.app_events from public, anon, authenticated;

create or replace function public.log_app_event(
  p_session_id text,
  p_platform text,
  p_event_name text,
  p_locale text default 'en',
  p_path text default null,
  p_ref_code text default null,
  p_utm_source text default null,
  p_utm_campaign text default null,
  p_props jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_session_id text;
  v_platform text;
  v_event_name text;
  v_locale text;
  v_path text;
  v_ref_code text;
  v_utm_source text;
  v_utm_campaign text;
  v_props jsonb;
begin
  v_session_id := left(btrim(coalesce(p_session_id, '')), 64);
  if char_length(v_session_id) < 8 then
    return;
  end if;

  v_platform := lower(btrim(coalesce(p_platform, '')));
  if v_platform not in ('web', 'ios') then
    return;
  end if;

  v_event_name := lower(btrim(coalesce(p_event_name, '')));
  if v_event_name !~ '^[a-z0-9_]{2,64}$' then
    return;
  end if;

  v_locale := lower(btrim(coalesce(p_locale, 'en')));
  if v_locale not in ('en', 'fr') then
    v_locale := 'en';
  end if;

  v_path := nullif(left(btrim(coalesce(p_path, '')), 200), '');

  v_ref_code := nullif(lower(btrim(coalesce(p_ref_code, ''))), '');
  if v_ref_code is not null and v_ref_code !~ '^[a-z0-9_-]{1,64}$' then
    v_ref_code := null;
  end if;

  v_utm_source := nullif(left(btrim(coalesce(p_utm_source, '')), 64), '');
  v_utm_campaign := nullif(left(btrim(coalesce(p_utm_campaign, '')), 64), '');

  v_props := case
    when p_props is null or jsonb_typeof(p_props) <> 'object' then '{}'::jsonb
    when pg_column_size(p_props) > 4096 then '{}'::jsonb
    else p_props
  end;

  insert into public.app_events (
    session_id,
    platform,
    event_name,
    locale,
    path,
    ref_code,
    utm_source,
    utm_campaign,
    props,
    user_id
  ) values (
    v_session_id,
    v_platform,
    v_event_name,
    v_locale,
    v_path,
    v_ref_code,
    v_utm_source,
    v_utm_campaign,
    v_props,
    auth.uid()
  );
end;
$$;

revoke all on function public.log_app_event(text, text, text, text, text, text, text, text, jsonb) from public;
grant execute on function public.log_app_event(text, text, text, text, text, text, text, text, jsonb) to anon, authenticated;

-- Launch & Founding Rider Waitlist

create table if not exists public.launch_waitlist (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  email text not null unique,
  locale text not null default 'en',
  source_page text not null default 'web',
  ref_code text,
  utm_source text,
  wants_testflight boolean not null default true,
  head_unit text,
  constraint launch_waitlist_email_format check (
    char_length(email) between 5 and 254
    and email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'
  ),
  constraint launch_waitlist_locale_check check (locale in ('en', 'fr')),
  constraint launch_waitlist_source_len check (char_length(source_page) <= 64),
  constraint launch_waitlist_ref_format check (ref_code is null or ref_code ~ '^[a-z0-9_-]{1,64}$'),
  constraint launch_waitlist_utm_source_len check (utm_source is null or char_length(utm_source) <= 64),
  constraint launch_waitlist_head_unit_check check (
    head_unit is null or head_unit in ('garmin', 'wahoo', 'hammerhead', 'none', 'other')
  )
);

create index if not exists idx_launch_waitlist_created_at
  on public.launch_waitlist (created_at desc);

alter table public.launch_waitlist enable row level security;

revoke all on table public.launch_waitlist from public, anon, authenticated;

create or replace function public.join_launch_waitlist(
  p_email text,
  p_locale text default 'en',
  p_source_page text default 'web',
  p_ref_code text default null,
  p_utm_source text default null,
  p_wants_testflight boolean default true,
  p_head_unit text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text;
  v_locale text;
  v_source_page text;
  v_ref_code text;
  v_utm_source text;
  v_head_unit text;
  v_is_insert boolean;
begin
  v_email := lower(btrim(coalesce(p_email, '')));
  if char_length(v_email) < 5 or char_length(v_email) > 254 or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'invalid_email';
  end if;

  v_locale := lower(btrim(coalesce(p_locale, 'en')));
  if v_locale not in ('en', 'fr') then
    v_locale := 'en';
  end if;

  v_source_page := coalesce(nullif(left(btrim(coalesce(p_source_page, '')), 64), ''), 'web');

  v_ref_code := nullif(lower(btrim(coalesce(p_ref_code, ''))), '');
  if v_ref_code is not null and v_ref_code !~ '^[a-z0-9_-]{1,64}$' then
    v_ref_code := null;
  end if;

  v_utm_source := nullif(left(btrim(coalesce(p_utm_source, '')), 64), '');

  v_head_unit := nullif(lower(btrim(coalesce(p_head_unit, ''))), '');
  if v_head_unit is not null and v_head_unit not in ('garmin', 'wahoo', 'hammerhead', 'none', 'other') then
    v_head_unit := 'other';
  end if;

  insert into public.launch_waitlist (
    email,
    locale,
    source_page,
    ref_code,
    utm_source,
    wants_testflight,
    head_unit
  ) values (
    v_email,
    v_locale,
    v_source_page,
    v_ref_code,
    v_utm_source,
    coalesce(p_wants_testflight, true),
    v_head_unit
  )
  on conflict (email) do update
    set updated_at = now(),
        head_unit = coalesce(excluded.head_unit, public.launch_waitlist.head_unit),
        wants_testflight = coalesce(excluded.wants_testflight, public.launch_waitlist.wants_testflight)
  returning (xmax = 0) into v_is_insert;

  return jsonb_build_object(
    'status',
    case when coalesce(v_is_insert, false) then 'joined' else 'already_joined' end
  );
end;
$$;

revoke all on function public.join_launch_waitlist(text, text, text, text, text, boolean, text) from public;
grant execute on function public.join_launch_waitlist(text, text, text, text, text, boolean, text) to anon, authenticated;

-- Admin-only weekly summary view (revoked from public, anon, authenticated)

create or replace view public.v_weekly_growth_summary
with (security_invoker = true) as
select
  now() as snapshot_at,
  (select count(*) from public.app_events where created_at >= now() - interval '7 days' and platform = 'web' and event_name = 'session_started') as web_sessions_7d,
  (select count(*) from public.app_events where created_at >= now() - interval '7 days' and platform = 'web' and event_name = 'tool_opened') as tools_opened_7d,
  (select count(*) from public.app_events where created_at >= now() - interval '7 days' and platform = 'ios' and event_name = 'app_opened') as ios_opens_7d,
  (select count(*) from public.app_events where created_at >= now() - interval '7 days' and event_name = 'headunit_course_pushed') as headunit_pushes_7d,
  (select count(*) from public.app_events where created_at >= now() - interval '7 days' and event_name in ('share_card_exported', 'plan_link_shared', 'stem_sticker_printed')) as shares_exports_7d,
  (select count(*) from public.app_events where created_at >= now() - interval '7 days' and event_name = 'account_signed_up') as new_accounts_7d,
  (select count(*) from public.launch_waitlist) as waitlist_total,
  (select count(*) from public.launch_waitlist where head_unit = 'wahoo') as waitlist_wahoo_testers,
  (select count(*) from public.rider_profiles) as rider_profiles_total,
  (select count(*) from public.user_trips where deleted_at is null) as trips_total,
  (select count(*) from public.shared_plans) as shared_plans_total;

revoke all on public.v_weekly_growth_summary from public, anon, authenticated;
