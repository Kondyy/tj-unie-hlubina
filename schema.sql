-- =====================================================================
--  TJ SOKOL – databázové schéma pro Supabase (PostgreSQL)
--
--  JAK POUŽÍT
--    1) Supabase → SQL Editor → New query → vložte celý tento soubor → Run.
--       (Skript je opakovatelný – lze ho spustit znovu po úpravě.)
--    2) Authentication → Providers → Email: vypněte "Allow new users to sign up"
--       (účty zakládá pouze správce přes Edge Function admin-users).
--    3) Vytvořte prvního správce (viz KONEC SOUBORU).
--
--  ROLE (sloupec profiles.role):  p = rodič,  c = trenér,  v = vedení,  a = správce,
--                                  s = šéftrenér mládeže (vidí vše jako trenér, ve všech kategoriích, ale nic neupravuje)
--
--  OPRÁVNĚNÍ (vynucuje databáze přes Row Level Security – ne jen aplikace):
--    rodič   – vidí jen své přiřazené děti + události/zápasy/chat jejich kategorie
--    trenér  – vidí hráče, události a chat své kategorie
--    vedení  – vidí a spravuje vše (kromě týmových chatů a trenérského deníku)
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. TABULKY
-- ---------------------------------------------------------------------

-- Uživatelé aplikace (1:1 s auth.users). Účet zakládá jen správce.
create table if not exists public.profiles (
  id         uuid primary key references auth.users(id) on delete cascade,
  email      text,
  name       text not null default '',
  role       text not null default 'p' check (role in ('p','c','v','a','s')),
  team       text,                                   -- kategorie trenéra (U7, U9…)
  created_at timestamptz not null default now()
);

-- Hráči (členové klubu). Pole "post" se záměrně neeviduje.
create table if not exists public.players (
  id           uuid primary key default gen_random_uuid(),
  short_name   text not null unique,                 -- krátké jméno "Adam K." (klíč v aplikaci)
  full_name    text not null,
  team         text not null,                        -- kategorie (U9…)
  jersey_no    int,
  birth_year   int,
  allergies    text not null default '',
  limitations  text not null default '',
  matches      int  not null default 0,
  goals        int  not null default 0,
  att_present  int  not null default 0,              -- docházka z dřívějška (přítomen)
  att_total    int  not null default 0,              -- docházka z dřívějška (celkem)
  doc_status   text not null default 'wait' check (doc_status in ('ok','exp','wait')),  -- zdravotní prohlídka
  photo        text not null default '',             -- fotka (data URL, 256 px)
  parents      jsonb not null default '[{"n":"","ph":"","em":""}]',   -- kontakty rodičů
  created_at   timestamptz not null default now()
);

-- Soukromá poznámka trenéra k hráči (rodič ji nevidí)
create table if not exists public.player_coach (
  player_id    uuid primary key references public.players(id) on delete cascade,
  trainer_note text not null default ''
);

-- Který rodičovský účet patří ke kterému dítěti
create table if not exists public.parent_players (
  parent_id  uuid not null references public.profiles(id) on delete cascade,
  player_id  uuid not null references public.players(id)  on delete cascade,
  primary key (parent_id, player_id)
);

-- Příspěvky a jejich zaplacení
create table if not exists public.pay_items (
  id     bigint generated always as identity primary key,
  name   text not null,
  amount int  not null default 0,
  sort   int  not null default 0
);
create table if not exists public.player_payments (
  player_id uuid   not null references public.players(id)   on delete cascade,
  item_id   bigint not null references public.pay_items(id)  on delete cascade,
  paid      boolean not null default false,
  primary key (player_id, item_id)
);

-- Tréninky a zápasy
create table if not exists public.events (
  id          bigint generated always as identity primary key,
  kind        text not null check (kind in ('t','z')),     -- t trénink, z zápas
  team        text not null,
  event_date  date not null,
  time        text not null default '16:00',
  place       text not null default '',
  meet        text not null default '',
  coach       text not null default '',
  opponent    text not null default '',
  cancelled   boolean not null default false,
  created_by  uuid default auth.uid(),
  created_at  timestamptz not null default now()
);

-- Odehrané zápasy
create table if not exists public.results (
  id         bigint generated always as identity primary key,
  team       text not null,
  played_on  date not null,
  opponent   text not null,
  home       boolean not null default true,
  score_us   int not null default 0,
  score_them int not null default 0,
  scorers    jsonb not null default '{}'               -- {"Adam K.": 2}
);

-- Docházka + omluvy (jeden řádek = hráč × událost)
--   state    – značí trenér:  P přítomen / O omluven / N neomluven
--   response – odpověď rodiče: y zúčastní se / n omluven (+ reason, note)
create table if not exists public.attendance (
  id         bigint generated always as identity primary key,
  event_id   bigint not null references public.events(id)  on delete cascade,
  player_id  uuid   not null references public.players(id) on delete cascade,
  state      text check (state in ('P','O','N')),
  response   text check (response in ('y','n')),
  reason     text,
  note       text,
  carpool    text,                                   -- o1..o4 nabízím místa / s hledám odvoz
  updated_at timestamptz not null default now(),
  unique (event_id, player_id)
);

-- Účast trenéra na akci
create table if not exists public.coach_attendance (
  event_id bigint not null references public.events(id) on delete cascade,
  coach_id uuid   not null default auth.uid() references public.profiles(id) on delete cascade,
  state    text   not null check (state in ('y','n')),
  primary key (event_id, coach_id)
);

-- Nominace hráčů na zápas
create table if not exists public.nominations (
  event_id  bigint not null references public.events(id)  on delete cascade,
  player_id uuid   not null references public.players(id)  on delete cascade,
  primary key (event_id, player_id)
);

-- Trenérský deník (štítky g/r/y)
create table if not exists public.notes (
  id         bigint generated always as identity primary key,
  player_id  uuid not null references public.players(id) on delete cascade,
  tag        text not null check (tag in ('g','r','y')),
  body       text not null,
  author_id  uuid default auth.uid(),
  created_at timestamptz not null default now()
);

-- Plánovač hřišť (opakující se týdenní rozvrh; day 0 = pondělí, minuty od půlnoci)
create table if not exists public.plan (
  id        bigint generated always as identity primary key,
  day       int  not null check (day between 0 and 6),
  field     text not null,
  team      text not null,
  start_min int  not null,
  end_min   int  not null check (end_min > start_min)
);

-- ---------------------------------------------------------------------
-- Doplňky (verze 2): profil uživatele, vazba trenér → rodič, tréninky z rozvrhu hřišť
-- ---------------------------------------------------------------------
alter table public.profiles add column if not exists phone text not null default '';
alter table public.profiles add column if not exists must_change_password boolean not null default false;   -- true = po přihlášení vynutit změnu hesla
alter table public.profiles add column if not exists created_by uuid references public.profiles(id) on delete set null;   -- kdo účet založil
alter table public.events   add column if not exists plan_id bigint references public.plan(id) on delete set null;       -- trénink vznikl z rozvrhu hřišť
create unique index if not exists events_plan_date_uq on public.events(plan_id, event_date) where plan_id is not null;

-- Týmový chat kategorie
create table if not exists public.chat_messages (
  id          bigint generated always as identity primary key,
  team        text not null,
  sender_id   uuid default auth.uid() references public.profiles(id) on delete set null,   -- smazání účtu zprávy nesmaže
  sender_name text not null default '',
  sender_role text not null default '',
  body        text not null check (length(btrim(body)) > 0 and length(body) <= 2000),
  created_at  timestamptz not null default now()
);
create index if not exists chat_messages_team_idx on public.chat_messages(team, id);

-- Zprávy vedení klubu (kind: all / trainers / user)
create table if not exists public.club_messages (
  id           bigint generated always as identity primary key,
  sender_id    uuid default auth.uid() references public.profiles(id) on delete set null,
  sender_name  text not null default '',
  sender_role  text not null default '',
  kind         text not null check (kind in ('all','trainers','user')),
  recipient_id uuid references public.profiles(id) on delete cascade,
  subject      text not null default '',
  body         text not null,
  created_at   timestamptz not null default now()
);

-- Notifikace (zvonek). aud = komu patří:
--   a všem · T všem trenérům · V vedení · C trenérům kategorie "team"
--   P rodičům kategorie "team" · K rodičům dítěte "kid" · U jednomu uživateli (to_user)
--   H jen šéftrenérům mládeže, kteří si kategorii "team" a druh "kind" zapnuli v Nastavení
create table if not exists public.notifications (
  id         bigint generated always as identity primary key,
  aud        text not null check (aud in ('a','T','V','C','P','K','U')),
  to_user    uuid references public.profiles(id) on delete cascade,
  team       text,
  kid        text,
  text       text not null,
  tab        text,
  sub        text,
  cnt        int  not null default 1,
  by_user    uuid default auth.uid() references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
-- Druh upozornění pro šéftrenéra mládeže: exc omluvy · new nová akce · chg zrušení/změna · res výsledek · coach trenér nepřijde
alter table public.notifications add column if not exists kind text;
alter table public.notifications drop constraint if exists notifications_aud_check;
alter table public.notifications add constraint notifications_aud_check check (aud in ('a','T','V','C','P','K','U','H'));
create table if not exists public.notification_reads (
  notif_id bigint not null references public.notifications(id) on delete cascade,
  user_id  uuid   not null default auth.uid() references public.profiles(id) on delete cascade,
  primary key (notif_id, user_id)
);

-- Kam až uživatel zprávy přečetl: cnt = id poslední přečtené zprávy (klíč "U9" = chat kategorie, "inbox" = zprávy od klubu)
create table if not exists public.read_state (
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  key     text not null,
  cnt     int  not null default 0,
  primary key (user_id, key)
);


-- ---------------------------------------------------------------------
-- 2. POMOCNÉ FUNKCE (SECURITY DEFINER = obejdou RLS, aby se předešlo rekurzi)
-- ---------------------------------------------------------------------
create or replace function public.app_role() returns text
language sql stable security definer set search_path = public as
$$ select role from public.profiles where id = auth.uid() $$;

create or replace function public.app_team() returns text
language sql stable security definer set search_path = public as
$$ select team from public.profiles where id = auth.uid() $$;

create or replace function public.is_mgmt() returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce((select role in ('v','a') from public.profiles where id = auth.uid()), false) $$;   -- vedení i správce

-- Správce (role 'a') smí úplně vše, včetně práce za trenéra libovolné kategorie a správy účtů vedení
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce((select role = 'a' from public.profiles where id = auth.uid()), false) $$;

-- Šéftrenér mládeže (role 's'): čte vše jako trenér, a to ve všech kategoriích; tréninky, zápasy ani docházku neupravuje
create or replace function public.is_head() returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce((select role = 's' from public.profiles where id = auth.uid()), false) $$;

-- Chce šéftrenér mládeže uid upozornění druhu k z kategorie t? (Nastavení → user_prefs.notif.hd = {"teams":["U9"],"exc":false,"new":true,…})
-- plpgsql: tabulka user_prefs vzniká až níže v souboru
create or replace function public.head_wants(uid uuid, t text, k text) returns boolean
language plpgsql stable security definer set search_path = public as
$$ declare h jsonb; begin
  if uid is null or t is null or k is null then return false; end if;
  select up.notif -> 'hd' into h from public.user_prefs up join public.profiles p on p.id = up.user_id
   where up.user_id = uid and p.role = 's';
  return h is not null and jsonb_typeof(h -> 'teams') = 'array' and (h -> 'teams') ? t and coalesce(h ->> k, 'false') = 'true';
end $$;

-- Má přihlášený rodič aspoň jedno dítě v kategorii?
create or replace function public.parent_has_team(t text) returns boolean
language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.parent_players pp join public.players pl on pl.id = pp.player_id
                  where pp.parent_id = auth.uid() and pl.team = t) $$;

-- Smí přihlášený uživatel vidět kategorii (události, zápasy)?
create or replace function public.can_see_team(t text) returns boolean
language sql stable security definer set search_path = public as
$$ select public.is_mgmt() or public.is_head()
       or (public.app_role() = 'c' and public.app_team() = t)
       or (public.app_role() = 'p' and public.parent_has_team(t)) $$;

-- Smí přihlášený uživatel psát/číst chat kategorie? (vedení ne)
create or replace function public.can_chat(t text) returns boolean
language sql stable security definer set search_path = public as
$$ select (public.app_role() = 'c' and public.app_team() = t)
       or (public.app_role() = 'c' and t = 'T-' || public.app_team())       -- interní chat trenérů kategorie (team = 'T-U9')
       or public.is_admin()                                                  -- správce smí do všech chatů
       or public.is_head()                                                   -- šéftrenér mládeže také (chat není úprava tréninků)
       or (public.app_role() = 'p' and public.parent_has_team(t)) $$;

-- Smí přihlášený uživatel vidět hráče?
create or replace function public.can_see_player(pid uuid) returns boolean
language sql stable security definer set search_path = public as
$$ select public.is_mgmt() or public.is_head()
       or exists (select 1 from public.players pl where pl.id = pid and public.app_role() = 'c' and pl.team = public.app_team())
       or exists (select 1 from public.parent_players pp where pp.player_id = pid and pp.parent_id = auth.uid()) $$;

-- Smí přihlášený uživatel upravovat hráče? (trenér své kategorie, vedení)
create or replace function public.can_edit_player(pid uuid) returns boolean
language sql stable security definer set search_path = public as
$$ select public.is_mgmt()
       or exists (select 1 from public.players pl where pl.id = pid and public.app_role() = 'c' and pl.team = public.app_team()) $$;

-- Smí uživatel vidět notifikaci?
create or replace function public.notif_visible(p_aud text, p_to uuid, p_team text, p_kid text) returns boolean
language sql stable security definer set search_path = public as
$$ select p_to = auth.uid()
       or p_aud = 'a'
       or (p_aud = 'T' and public.app_role() in ('c','s'))
       or (p_aud = 'V' and public.app_role() in ('v','a'))
       or (p_aud = 'C' and public.app_role() = 'c' and public.app_team() = p_team)
       or (p_aud = 'P' and public.app_role() = 'p' and public.parent_has_team(p_team))
       or (p_aud = 'K' and public.app_role() = 'p' and exists (
              select 1 from public.parent_players pp join public.players pl on pl.id = pp.player_id
              where pp.parent_id = auth.uid() and pl.short_name = p_kid)) $$;

-- Trenér smí vidět rodiče, které sám založil nebo kteří mají dítě v jeho kategorii
create or replace function public.coach_sees_parent(pid uuid) returns boolean
language sql stable security definer set search_path = public as
$$ select public.app_role() = 'c' and exists (
     select 1 from public.profiles pr where pr.id = pid and pr.role = 'p' and (
       pr.created_by = auth.uid()
       or exists (select 1 from public.parent_players pp join public.players pl on pl.id = pp.player_id
                  where pp.parent_id = pid and pl.team = public.app_team()))) $$;

-- Smí trenér přiřadit/odebrat dítě tomuto rodiči? (dítě z jeho kategorie + rodič, kterého smí vidět)
create or replace function public.coach_can_link(parent uuid, pid uuid) returns boolean
language sql stable security definer set search_path = public as
$$ select public.app_role() = 'c'
       and exists (select 1 from public.players pl where pl.id = pid and pl.team = public.app_team())
       and public.coach_sees_parent(parent) $$;

-- Uživatel upraví svůj profil (jméno, telefon). Roli ani e-mail takto změnit nelze.
create or replace function public.update_my_profile(p_name text, p_phone text) returns void
language plpgsql security definer set search_path = public as
$$ begin
  update public.profiles set name  = coalesce(nullif(btrim(p_name), ''), name),
                             phone = left(btrim(coalesce(p_phone, '')), 40)
   where id = auth.uid();
end $$;

-- Uživatel potvrdí, že si změnil počáteční heslo (heslo samotné mění přímo Supabase Auth)
create or replace function public.password_changed() returns void
language plpgsql security definer set search_path = public as
$$ begin update public.profiles set must_change_password = false where id = auth.uid(); end $$;

-- Jméno trenéra u jeho účasti (rodiče profily trenérů nevidí, příjmení se ukazuje u události)
alter table public.coach_attendance add column if not exists coach_name text not null default '';
alter table public.coach_attendance add column if not exists ev_kind text;      -- t trénink / z zápas (kvůli výpočtu docházky trenéra)
alter table public.coach_attendance add column if not exists ev_date date;      -- datum události
create or replace function public.catt_fill_name() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  new.coach_name := coalesce((select name from public.profiles where id = new.coach_id), '');
  select kind, event_date into new.ev_kind, new.ev_date from public.events where id = new.event_id;
  return new;
end $$;
drop trigger if exists catt_fill_name on public.coach_attendance;
create trigger catt_fill_name before insert or update on public.coach_attendance for each row execute function public.catt_fill_name();
update public.coach_attendance c set coach_name = coalesce(p.name, '') from public.profiles p where p.id = c.coach_id and c.coach_name = '';
update public.coach_attendance c set ev_kind = e.kind, ev_date = e.event_date from public.events e where e.id = c.event_id and c.ev_date is null;

-- Hřiště C je Loučka (dříve se vedlo zvlášť jako „L“ / „Loučka“)
update public.plan set field = 'C' where field = 'L';
update public.events set place = 'Hřiště C – Loučka' where place in ('Loučka', 'Hřiště C');

-- Smazaný trénink z rozvrhu se nesmí hned znovu vytvořit: zapamatujeme si (rozvrh, datum), které se přeskakují
create table if not exists public.events_skip (plan_id bigint not null, event_date date not null, primary key (plan_id, event_date));
alter table public.events_skip enable row level security;
create or replace function public.events_remember_delete() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  if old.plan_id is not null and old.kind = 't' then
    insert into public.events_skip(plan_id, event_date) values (old.plan_id, old.event_date) on conflict do nothing;
  end if;
  return old;
end $$;
drop trigger if exists events_remember_delete on public.events;
create trigger events_remember_delete before delete on public.events for each row execute function public.events_remember_delete();

-- Z rozvrhu hřišť vytvoří tréninky pro týden začínající week_start (pondělí): každý řádek rozvrhu = jeden trénink
-- kategorie v daný den a čas. Je opakovatelná – existující tréninky nezdvojuje. Vrací počet nově vytvořených.
create or replace function public.sync_plan_events(week_start date) returns int
language plpgsql security definer set search_path = public as
$$ declare n int; begin
  if week_start < current_date - 7 or week_start > current_date + 90 then raise exception 'week out of range'; end if;
  insert into public.events (kind, team, event_date, time, place, meet, coach, opponent, cancelled, plan_id, created_by)
  select 't', p.team, week_start + p.day,
         lpad((p.start_min / 60)::text, 2, '0') || ':' || lpad((p.start_min % 60)::text, 2, '0'),
         case p.field when 'Hala' then 'Hala' when 'B' then 'Hřiště B – Umělka' when 'C' then 'Hřiště C – Loučka' else 'Hřiště ' || p.field end,
         '15 min předem',
         coalesce((select pr.name from public.profiles pr where pr.role = 'c' and pr.team = p.team order by pr.created_at limit 1), ''),
         '', false, p.id, auth.uid()
    from public.plan p
   where not exists (select 1 from public.events e where e.plan_id = p.id and e.event_date = week_start + p.day)
     and not exists (select 1 from public.events_skip k where k.plan_id = p.id and k.event_date = week_start + p.day)
     and not exists (select 1 from public.events e where e.team = p.team and e.kind = 't' and e.event_date = week_start + p.day
                       and e.time = lpad((p.start_min / 60)::text, 2, '0') || ':' || lpad((p.start_min % 60)::text, 2, '0'))
  on conflict do nothing;
  get diagnostics n = row_count;
  return n;
end $$;

-- ---------------------------------------------------------------------
-- Doplňky (verze 3): správce, kategorie, souhlasy, variabilní symbol, nastavení, push
-- ---------------------------------------------------------------------
alter table public.profiles add column if not exists consent_at timestamptz;                       -- kdy uživatel potvrdil souhlas se zpracováním údajů
alter table public.profiles add column if not exists photo_consent boolean not null default false; -- souhlas s focením dětí
create sequence if not exists public.player_vs_seq start 1001;
alter table public.players add column if not exists vs bigint;                                      -- variabilní symbol plateb hráče
alter table public.players alter column vs set default nextval('public.player_vs_seq');
update public.players set vs = nextval('public.player_vs_seq') where vs is null;
create unique index if not exists players_vs_uq on public.players(vs);

create table if not exists public.teams (            -- kategorie klubu (spravuje vedení)
  name text primary key,
  sort int not null default 0
);
insert into public.teams (name, sort) values ('U7', 7), ('U8', 8), ('U9', 9), ('U11', 11) on conflict do nothing;

create table if not exists public.settings (         -- veřejná nastavení klubu (číslo účtu, VAPID veřejný klíč…)
  key   text primary key,
  value text not null default ''
);

create table if not exists public.app_config (       -- soukromá nastavení (jen databázové funkce): push_url, push_secret
  key   text primary key,
  value text not null default ''
);

create table if not exists public.push_subscriptions (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  endpoint   text not null unique,
  p256dh     text not null,
  auth       text not null,
  created_at timestamptz not null default now()
);

-- Pojistka: vedení nesmí měnit role vedení/správce ani povyšovat; to smí jen správce
create or replace function public.profiles_guard() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  if auth.uid() is not null and not public.is_admin() then
    if new.role is distinct from old.role and (new.role in ('v','a') or old.role in ('v','a')) then
      raise exception 'Role vedení a správce smí měnit jen správce.';
    end if;
    if old.role in ('v','a') and old.id <> auth.uid() then
      raise exception 'Účty vedení a správce smí upravovat jen správce.';
    end if;
  end if;
  return new;
end $$;
drop trigger if exists profiles_guard on public.profiles;
create trigger profiles_guard before update on public.profiles
  for each row execute function public.profiles_guard();

-- Souhlas se zpracováním údajů (a volitelně s focením)
create or replace function public.save_consent(p_photo boolean) returns void
language plpgsql security definer set search_path = public as
$$ begin
  update public.profiles set consent_at = now(), photo_consent = coalesce(p_photo, false) where id = auth.uid();
end $$;

-- Veřejný VAPID klíč pro push notifikace
create or replace function public.push_public_key() returns text
language sql stable security definer set search_path = public as
$$ select value from public.settings where key = 'vapid_public' $$;

-- Komu patří notifikace (pro odeslání push): stejná pravidla jako notif_visible, jen počítaná za všechny uživatele
create or replace function public.notif_recipients(n public.notifications) returns setof uuid
language sql stable security definer set search_path = public as
$$ select distinct u from (
     select n.to_user as u where n.to_user is not null
     union all select id from public.profiles where n.aud = 'a'
     union all select id from public.profiles where n.aud = 'T' and role = 'c'
     union all select id from public.profiles where n.aud = 'V' and role in ('v','a')
     union all select id from public.profiles where n.aud = 'C' and role = 'c' and team = n.team
     union all select pp.parent_id from public.parent_players pp join public.players pl on pl.id = pp.player_id
               where n.aud = 'P' and pl.team = n.team
     union all select pp.parent_id from public.parent_players pp join public.players pl on pl.id = pp.player_id
               where n.aud = 'K' and pl.short_name = n.kid
     union all select p.id from public.profiles p                      -- šéftrenéři mládeže podle svého nastavení
               where n.aud in ('C','V','H') and p.role = 's' and public.head_wants(p.id, n.team, n.kind)
   ) x where u is not null and u is distinct from n.by_user $$;

-- Po vložení notifikace odešle (pokud je nastavená) Edge Function send-push přes pg_net.
-- Nastavení: viz README – app_config: push_url, push_secret. Chyba odeslání nikdy neblokuje vložení notifikace.
create or replace function public.notifications_push() returns trigger
language plpgsql security definer set search_path = public as
$$ declare url text; sec text; ids uuid[]; quiet uuid[]; begin
  select value into url from public.app_config where key = 'push_url';
  select value into sec from public.app_config where key = 'push_secret';
  if coalesce(url, '') = '' then return new; end if;
  select array_agg(x) filter (where not public.in_quiet(x)), array_agg(x) filter (where public.in_quiet(x)) into ids, quiet
    from public.notif_recipients(new) x
    where not exists (select 1 from public.user_prefs up where up.user_id = x
      and (up.notif ->> 'all' = 'false' or up.notif ->> public.notif_cat(new.tab, new.sub) = 'false'));
  if quiet is not null then                                          -- noční klid: push se pošle souhrnně ráno (viz flush_push_queue)
    insert into public.push_queue (user_id, text) select unnest(quiet), new.text;
  end if;
  if ids is null then return new; end if;
  perform net.http_post(url := url,
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', coalesce(sec, '')),
    body := jsonb_build_object('user_ids', ids, 'text', new.text, 'tab', new.tab, 'sub', new.sub));
  return new;
exception when others then
  return new;
end $$;
drop trigger if exists notifications_push on public.notifications;
create trigger notifications_push after insert on public.notifications
  for each row execute function public.notifications_push();

-- Rodič nahraje zdravotní prohlídku → čeká na schválení
create or replace function public.upload_doc(pid uuid) returns void
language plpgsql security definer set search_path = public as
$$ begin
  if not public.can_see_player(pid) then raise exception 'forbidden'; end if;
  update public.players set doc_status = 'wait' where id = pid;
end $$;


-- ---------------------------------------------------------------------
-- 3. TRIGGERY
-- ---------------------------------------------------------------------

-- Nový účet v auth.users → řádek v profiles. Role z metadat se IGNORUJE
-- (jinak by si ji mohl nastavit kdokoli při registraci); roli nastaví správce
-- přes Edge Function / panel Uživatelé.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  insert into public.profiles (id, email, name, role)
  values (new.id, new.email, coalesce(new.raw_user_meta_data->>'name', ''), 'p')
  on conflict (id) do nothing;
  return new;
end $$;

-- Pozn.: na auth.users lze vytvořit trigger jen z SQL Editoru (role postgres).
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Změna e-mailu v auth.users se přenese do profilu
create or replace function public.sync_user_email() returns trigger
language plpgsql security definer set search_path = public as
$$ begin update public.profiles set email = new.email where id = new.id; return new; end $$;
drop trigger if exists on_auth_user_email on auth.users;
create trigger on_auth_user_email after update of email on auth.users
  for each row execute function public.sync_user_email();

-- Chat: jméno a role odesílatele doplní databáze (nelze podvrhnout) + upozornění ostatním členům
create or replace function public.chat_before_insert() returns trigger
language plpgsql security definer set search_path = public as
$$ declare p public.profiles; begin
  select * into p from public.profiles where id = auth.uid();
  new.sender_id   := auth.uid();
  new.sender_name := p.name;
  new.sender_role := case p.role when 'c' then 'Trenér' when 's' then 'Šéftrenér' when 'p' then 'Rodič' else 'Vedení' end;
  return new;
end $$;
drop trigger if exists chat_before_insert on public.chat_messages;
create trigger chat_before_insert before insert on public.chat_messages
  for each row execute function public.chat_before_insert();

create or replace function public.chat_after_insert() returns trigger
language plpgsql security definer set search_path = public as
$$ declare r record; n public.notifications; c int; coach_only boolean := new.team like 'T-%'; lbl text; sb text;
begin
  lbl := case when coach_only then 'trenérů ' || substr(new.team, 3) else new.team end;
  sb  := case when coach_only then 'coach' else 'team' end;
  for r in
    select id from public.profiles where role = 'c' and team = case when coach_only then substr(new.team, 3) else new.team end and id <> new.sender_id
    union
    select distinct pp.parent_id from public.parent_players pp join public.players pl on pl.id = pp.player_id
      where not coach_only and pl.team = new.team and pp.parent_id <> new.sender_id
  loop
    -- existující nepřečtené upozornění na chat se sloučí do jednoho
    select * into n from public.notifications x
      where x.aud = 'U' and x.to_user = r.id and x.tab = 'chat' and x.team = new.team
        and not exists (select 1 from public.notification_reads nr where nr.notif_id = x.id and nr.user_id = r.id)
      order by x.id desc limit 1;
    if found then
      c := n.cnt + 1;
      update public.notifications set cnt = c, created_at = now(), by_user = new.sender_id,
        text = format('💬 Chat %s: %s %s (naposledy %s)', lbl, c, case when c < 5 then 'nové zprávy' else 'nových zpráv' end, new.sender_name)
        where id = n.id;
    else
      insert into public.notifications (aud, to_user, team, text, tab, sub, cnt, by_user)
      values ('U', r.id, new.team, format('💬 Chat %s: nová zpráva od %s', lbl, new.sender_name), 'chat', sb, 1, new.sender_id);
    end if;
  end loop;
  return new;
end $$;
drop trigger if exists chat_after_insert on public.chat_messages;
create trigger chat_after_insert after insert on public.chat_messages
  for each row execute function public.chat_after_insert();

-- ---------------------------------------------------------------------
-- Automatické mazání starých zpráv chatu kategorie (i interního chatu trenérů 'T-U9').
-- Délku nastaví trenér kategorie (nebo vedení) v aplikaci v Nastavení; 0 = nemazat.
-- Mazání běží každou noc přes pg_cron (je i v bezplatném tarifu Supabase).
-- ---------------------------------------------------------------------
alter table public.teams add column if not exists chat_days int not null default 30 check (chat_days between 0 and 365);

create or replace function public.purge_chats() returns int
language plpgsql security definer set search_path = public as
$$ declare n int; begin
  delete from public.chat_messages m using public.teams t
    where (m.team = t.name or m.team = 'T-' || t.name) and t.chat_days > 0
      and m.created_at < now() - make_interval(days => t.chat_days);
  get diagnostics n = row_count;
  return n;
end $$;

create or replace function public.set_chat_days(t text, d int) returns void
language plpgsql security definer set search_path = public as
$$ begin
  if not (public.is_mgmt() or (public.app_role() = 'c' and public.app_team() = t)) then raise exception 'Délku mazání chatu smí měnit jen trenér kategorie nebo vedení.'; end if;
  if d not in (0, 7, 14, 30, 60, 90, 180, 365) then raise exception 'Neplatná délka mazání chatu.'; end if;
  update public.teams set chat_days = d where name = t;
  perform public.purge_chats();
end $$;

create extension if not exists pg_cron;
select cron.schedule('purge-old-chats', '15 2 * * *', 'select public.purge_chats()');   -- každou noc ve 2:15 UTC

-- ---------------------------------------------------------------------
-- Soukromé zprávy (jeden na jednoho): trenér ↔ trenér, trenér ↔ rodiče své kategorie, vedení/správce ↔ kdokoli.
-- Rodič smí psát jen trenérům kategorie svého dítěte (a odpovídat tomu, kdo mu napsal).
-- ---------------------------------------------------------------------
create table if not exists public.direct_messages (
  id         bigint generated always as identity primary key,
  from_id    uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  to_id      uuid not null references public.profiles(id) on delete cascade,
  from_name  text not null default '',
  to_name    text not null default '',
  body       text not null check (length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now(),
  check (from_id <> to_id)
);
create index if not exists direct_messages_to_idx   on public.direct_messages(to_id, id);
create index if not exists direct_messages_from_idx on public.direct_messages(from_id, id);

-- Má rodič p dítě v kategorii team?
create or replace function public.parent_in_team(p uuid, t text) returns boolean
language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.parent_players pp join public.players pl on pl.id = pp.player_id where pp.parent_id = p and pl.team = t) $$;

-- Domlouvají spolu rodiče a a b odvoz? (oba mají dítě v kategorii nadcházející akce a aspoň jeden z nich u ní nabízí / hledá odvoz)
create or replace function public.carpool_peers(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.events e
     where e.event_date >= current_date and not e.cancelled
       and public.parent_in_team(a, e.team) and public.parent_in_team(b, e.team)
       and exists (select 1 from public.attendance at join public.parent_players pp on pp.player_id = at.player_id
                    where at.event_id = e.id and coalesce(at.carpool, '') <> '' and pp.parent_id in (a, b))) $$;

-- Smí uživatel a poslat zprávu uživateli b?
create or replace function public.dm_can_send(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public as
$$ select a is distinct from b and exists (
     select 1 from public.profiles pa, public.profiles pb where pa.id = a and pb.id = b and (
          (pa.role <> 'p' and pb.role <> 'p')                                                      -- trenéři, vedení, správci mezi sebou
       or (pa.role in ('v','a','s') and pb.role = 'p')                                              -- vedení/správce/šéftrenér rodičům
       or (pa.role = 'c' and pb.role = 'p' and public.parent_in_team(b, pa.team))                   -- trenér rodičům své kategorie
       or (pa.role = 'p' and pb.role = 'c' and public.parent_in_team(a, pb.team))                   -- rodič trenérům kategorie svého dítěte
       or (pa.role = 'p' and exists (select 1 from public.direct_messages d where d.from_id = b and d.to_id = a))   -- odpověď tomu, kdo rodiči napsal
       or (pa.role = 'p' and pb.role = 'p' and public.carpool_peers(a, b))                         -- rodiče mezi sebou kvůli odvozu
     )) $$;

-- Komu může přihlášený uživatel nově napsat (seznam kontaktů)
create or replace function public.dm_contacts() returns table (id uuid, name text, role text, team text)
language sql stable security definer set search_path = public as
$$ select p.id, p.name, p.role, p.team from public.profiles p
    where p.id <> auth.uid()
      and ( (public.app_role() in ('v','a','s'))
         or (public.app_role() = 'c' and (p.role <> 'p' or public.parent_in_team(p.id, public.app_team())))
         or (public.app_role() = 'p' and p.role = 'c' and public.parent_in_team(auth.uid(), p.team)) )
    order by p.role, p.name $$;

-- Kontakty na trenéry kategorií, ve kterých hraje dítě přihlášeného rodiče (rodič jinak profily trenérů číst nesmí)
alter table public.profiles add column if not exists photo text not null default '';   -- fotka trenéra / vedení (data URL, čtverec 256 px)

-- Vlastní fotka: ukládá ji každý jen sobě (prázdná = odebrat); musí to být obrázek a nesmí být příliš velká
create or replace function public.set_my_photo(p_photo text) returns void
language plpgsql security definer set search_path = public as
$$ begin
  if coalesce(p_photo, '') <> '' and not ((p_photo ~ '^data:image/(jpeg|png|webp);base64,' and length(p_photo) <= 300000)
        or (p_photo like 'users/%' and public.photo_id(p_photo) = auth.uid())) then
    raise exception 'Neplatná fotka.';
  end if;
  update public.profiles set photo = coalesce(p_photo, '') where id = auth.uid();
end $$;
revoke all on function public.set_my_photo(text) from public, anon;
grant execute on function public.set_my_photo(text) to authenticated;

drop function if exists public.team_coaches();
create or replace function public.team_coaches() returns table (id uuid, name text, team text, email text, phone text, photo text)
language sql stable security definer set search_path = public as
$$ select p.id, p.name, p.team, p.email, p.phone, p.photo from public.profiles p
    where p.role = 'c' and public.app_role() = 'p'
      and public.parent_in_team(auth.uid(), p.team)
    order by p.team, p.name $$;
grant execute on function public.team_coaches() to authenticated;

-- ---------------------------------------------------------------------
--  Fotky: soukromé úložiště Supabase (bucket "photos"), do tabulek se ukládá jen cesta
--    players/<id hráče>-<čas>.jpg   (nahraje trenér kategorie / vedení)
--    users/<id uživatele>-<čas>.jpg  (nahraje si každý sám)
--  Dřívější fotky uložené přímo v tabulce (data:image…) aplikace sama převede do úložiště.
-- ---------------------------------------------------------------------
create or replace function public.photo_id(p_path text) returns uuid
language sql immutable set search_path = public as
$$ select nullif(substring(p_path from '^(?:players|users)/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})-[0-9]+\.jpg$'), '')::uuid $$;

-- Smí přihlášený fotku číst?
create or replace function public.photo_visible(p_path text) returns boolean
language sql stable security definer set search_path = public as
$$ select case
     when public.photo_id(p_path) is null then false
     when p_path like 'players/%' then public.can_see_player(public.photo_id(p_path))
     else public.photo_id(p_path) = auth.uid() or public.is_mgmt() or public.coach_sees_parent(public.photo_id(p_path))
          or exists (select 1 from public.profiles c where c.id = public.photo_id(p_path) and c.role = 'c'
                       and public.app_role() = 'p' and public.parent_in_team(auth.uid(), c.team)) end $$;

-- Smí přihlášený fotku nahrát / změnit / smazat?
create or replace function public.photo_writable(p_path text) returns boolean
language sql stable security definer set search_path = public as
$$ select case
     when public.photo_id(p_path) is null then false
     when p_path like 'players/%' then public.can_edit_player(public.photo_id(p_path))
     else public.photo_id(p_path) = auth.uid() or public.is_admin() end $$;
-- Správce nastaví fotku (cestu v úložišti, nebo prázdné = odebrat) kterémukoli uživateli
create or replace function public.admin_set_user_photo(p_user uuid, p_photo text) returns void
language plpgsql security definer set search_path = public as
$$ begin
  if not public.is_admin() then raise exception 'Jen správce.'; end if;
  if coalesce(p_photo, '') <> '' and public.photo_id(p_photo) is distinct from p_user then raise exception 'Neplatná fotka.'; end if;
  update public.profiles set photo = coalesce(p_photo, '') where id = p_user;
end $$;
revoke all on function public.admin_set_user_photo(uuid, text) from public, anon;
grant execute on function public.admin_set_user_photo(uuid, text) to authenticated;

revoke all on function public.photo_visible(text), public.photo_writable(text) from public, anon;
grant execute on function public.photo_visible(text), public.photo_writable(text) to authenticated;

do $$ begin
  if to_regclass('storage.objects') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
      values ('photos', 'photos', false, 300000, array['image/jpeg'])
      on conflict (id) do update set public = false, file_size_limit = 300000, allowed_mime_types = array['image/jpeg'];
    drop policy if exists photos_select on storage.objects;
    drop policy if exists photos_insert on storage.objects;
    drop policy if exists photos_update on storage.objects;
    drop policy if exists photos_delete on storage.objects;
    create policy photos_select on storage.objects for select to authenticated using (bucket_id = 'photos' and public.photo_visible(name));
    create policy photos_insert on storage.objects for insert to authenticated with check (bucket_id = 'photos' and public.photo_writable(name));
    create policy photos_update on storage.objects for update to authenticated using (bucket_id = 'photos' and public.photo_writable(name)) with check (bucket_id = 'photos' and public.photo_writable(name));
    create policy photos_delete on storage.objects for delete to authenticated using (bucket_id = 'photos' and public.photo_writable(name));
  end if;
end $$;

create or replace function public.dm_before_insert() returns trigger
language plpgsql security definer set search_path = public as
$$ declare a public.profiles; b public.profiles; begin
  select * into a from public.profiles where id = auth.uid();
  select * into b from public.profiles where id = new.to_id;
  new.from_id := auth.uid(); new.from_name := a.name; new.to_name := b.name;
  return new;
end $$;
drop trigger if exists dm_before_insert on public.direct_messages;
create trigger dm_before_insert before insert on public.direct_messages for each row execute function public.dm_before_insert();

-- Upozornění příjemci (zvonek + push)
create or replace function public.dm_after_insert() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  insert into public.notifications (aud, to_user, text, tab, sub, cnt, by_user)
  values ('U', new.to_id, '✉ ' || new.from_name || ': ' || left(new.body, 80) || case when length(new.body) > 80 then '…' else '' end, 'chat', 'dm', 1, new.from_id);
  return new;
end $$;
drop trigger if exists dm_after_insert on public.direct_messages;
create trigger dm_after_insert after insert on public.direct_messages for each row execute function public.dm_after_insert();

-- ---------------------------------------------------------------------
-- Přílohy ve zprávách (fotky a soubory) – chat kategorie, chat trenérů i soukromé zprávy.
-- Soubor leží v soukromém úložišti Supabase (bucket "chat"), ve zprávě je jen popis přílohy (att):
--   {"p": cesta, "n": původní název, "s": velikost v bajtech, "m": typ (MIME), "w"/"h": rozměry fotky (u videa rozměry náhledu),
--    "d": délka videa v sekundách, "c": 1 = text zprávy je jen popisek}
-- Video má vedle sebe náhled (obrázek z videa) jako <cesta videa>.jpg – vyrobí ho aplikace odesílatele.
-- Cesty:  t/<kategorie>/<id odesílatele>/<čas>-<název>   (chat kategorie, i 'T-U9' = chat trenérů)
--         d/<id odesílatele>/<id příjemce>/<čas>-<název>  (soukromá zpráva)
-- Číst smí, kdo vidí daný chat (can_chat) nebo je odesílatel/příjemce; nahrát jen do vlastní složky a tam, kam smí psát.
-- Fotky aplikace před odesláním zmenší (max. 1600 px, JPEG); limit souboru je 10 MB.
-- ---------------------------------------------------------------------
alter table public.chat_messages   add column if not exists att jsonb;
alter table public.direct_messages add column if not exists att jsonb;

-- Je hodnota z JSON celé číslo v rozsahu lo..hi? (pro rozměry, velikost a příznak přílohy)
create or replace function public.att_int(v jsonb, lo bigint, hi bigint) returns boolean
language sql immutable set search_path = public as
$$ select case when jsonb_typeof(v) = 'number' and (v #>> '{}') ~ '^[0-9]{1,12}$' then (v #>> '{}')::bigint between lo and hi else false end $$;

-- Příloha musí ležet ve složce odesílatele v tomtéž chatu (nelze podstrčit cizí soubor)
create or replace function public.msg_att_check() returns trigger
language plpgsql security definer set search_path = public as
$$ declare pre text; p text; begin
  if new.att is null then return new; end if;
  if tg_table_name = 'chat_messages' then pre := 't/' || new.team || '/' || auth.uid()::text || '/';
  else pre := 'd/' || auth.uid()::text || '/' || new.to_id::text || '/'; end if;
  p := case when jsonb_typeof(new.att) = 'object' then coalesce(new.att ->> 'p', '') else '' end;
  if left(p, length(pre)) <> pre or length(p) <= length(pre) or position('/' in substr(p, length(pre) + 1)) > 0
     or length(coalesce(new.att ->> 'n', '')) not between 1 and 200 or length(new.att::text) > 1000 then
    raise exception 'Neplatná příloha zprávy.';
  end if;
  -- Ostatní údaje přílohy aplikace vkládá do stránky → jen známé klíče a čísla jako čísla (ochrana proti vložení kódu)
  if exists (select 1 from jsonb_object_keys(new.att) k where k not in ('p','n','s','m','w','h','d','c'))
     or (new.att ? 's' and not public.att_int(new.att -> 's', 0, 10485760))
     or (new.att ? 'w' and not public.att_int(new.att -> 'w', 1, 20000))
     or (new.att ? 'h' and not public.att_int(new.att -> 'h', 1, 20000))
     or (new.att ? 'c' and not public.att_int(new.att -> 'c', 1, 1))
     or (new.att ? 'd' and not public.att_int(new.att -> 'd', 1, 86400))
     or (new.att ? 'm' and coalesce(new.att ->> 'm', '') not in ('',
           'image/jpeg','image/png','image/webp','image/gif','image/heic','image/heif',
           'application/pdf','text/plain','text/csv',
           'application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document',
           'application/vnd.ms-excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
           'application/vnd.ms-powerpoint','application/vnd.openxmlformats-officedocument.presentationml.presentation',
           'application/vnd.oasis.opendocument.text','application/vnd.oasis.opendocument.spreadsheet',
           'application/zip','application/x-zip-compressed',
           'video/mp4','video/quicktime','audio/mpeg','audio/mp4','audio/x-m4a')) then
    raise exception 'Neplatná příloha zprávy.';
  end if;
  return new;
end $$;
drop trigger if exists chat_att_check on public.chat_messages;
create trigger chat_att_check before insert or update of att on public.chat_messages for each row execute function public.msg_att_check();
drop trigger if exists dm_att_check on public.direct_messages;
create trigger dm_att_check before insert or update of att on public.direct_messages for each row execute function public.msg_att_check();

-- Smí přihlášený přílohu číst?
create or replace function public.chat_file_visible(p text) returns boolean
language sql stable security definer set search_path = public as
$$ select case split_part(p, '/', 1)
     when 't' then public.can_chat(split_part(p, '/', 2))
     when 'd' then (select auth.uid()::text) in (split_part(p, '/', 2), split_part(p, '/', 3))
     else false end $$;

-- Smí přihlášený přílohu nahrát? (jen do své složky a do chatu, kam smí psát)
create or replace function public.chat_file_writable(p text) returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce(array_length(string_to_array(p, '/'), 1) = 4 and case split_part(p, '/', 1)
     when 't' then split_part(p, '/', 3) = (select auth.uid()::text) and public.can_chat(split_part(p, '/', 2))
     when 'd' then split_part(p, '/', 2) = (select auth.uid()::text)
                   and split_part(p, '/', 3) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                   and public.dm_can_send(auth.uid(), split_part(p, '/', 3)::uuid)
     else false end, false) $$;

-- Smazat smí odesílatel (zrušené odeslání) a správce (úklid souborů po smazaných zprávách)
create or replace function public.chat_file_deletable(p text) returns boolean
language sql stable security definer set search_path = public as
$$ select public.is_admin() or case split_part(p, '/', 1)
     when 't' then split_part(p, '/', 3) = (select auth.uid()::text)
     when 'd' then split_part(p, '/', 2) = (select auth.uid()::text)
     else false end $$;

-- Soubory, ke kterým už žádná zpráva není (zprávy smazalo automatické mazání chatu) – aplikace správce je smaže z úložiště.
-- (Přímo z SQL soubory v úložišti mazat nejdou, proto to dělá aplikace přes Storage API.)
create or replace function public.chat_orphan_files() returns setof text
language plpgsql stable security definer set search_path = public as
$$ begin
  if not public.is_admin() then return; end if;
  return query select o.name from storage.objects o
    where o.bucket_id = 'chat' and o.created_at < now() - interval '1 day'
      and not exists (select 1 from public.chat_messages m where o.name in (m.att ->> 'p', (m.att ->> 'p') || '.jpg'))
      and not exists (select 1 from public.direct_messages d where o.name in (d.att ->> 'p', (d.att ->> 'p') || '.jpg'))
    limit 200;
end $$;

do $$ begin
  if to_regclass('storage.objects') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
      values ('chat', 'chat', false, 10485760, array[
        'image/jpeg','image/png','image/webp','image/gif','image/heic','image/heif',
        'application/pdf','text/plain','text/csv',
        'application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.ms-excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'application/vnd.ms-powerpoint','application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'application/vnd.oasis.opendocument.text','application/vnd.oasis.opendocument.spreadsheet',
        'application/zip','application/x-zip-compressed',
        'video/mp4','video/quicktime','audio/mpeg','audio/mp4','audio/x-m4a'])
      on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;
    drop policy if exists chatf_select on storage.objects;
    drop policy if exists chatf_insert on storage.objects;
    drop policy if exists chatf_delete on storage.objects;
    create policy chatf_select on storage.objects for select to authenticated using (bucket_id = 'chat' and public.chat_file_visible(name));
    create policy chatf_insert on storage.objects for insert to authenticated with check (bucket_id = 'chat' and public.chat_file_writable(name));
    create policy chatf_delete on storage.objects for delete to authenticated using (bucket_id = 'chat' and public.chat_file_deletable(name));
  end if;
end $$;

-- Zprávy vedení: odesílatele doplní databáze
create or replace function public.club_before_insert() returns trigger
language plpgsql security definer set search_path = public as
$$ declare p public.profiles; begin
  select * into p from public.profiles where id = auth.uid();
  new.sender_id := auth.uid(); new.sender_name := p.name; new.sender_role := 'Vedení';
  return new;
end $$;
drop trigger if exists club_before_insert on public.club_messages;
create trigger club_before_insert before insert on public.club_messages
  for each row execute function public.club_before_insert();

-- Kdy rodič naposledy odpověděl (potvrdil účast / omluvil). Mění se jen změnou odpovědi, ne značkou trenéra.
alter table public.attendance add column if not exists responded_at timestamptz;

-- Uzávěrka odpovědí rodičů u tréninku: 30 minut před začátkem (čas akce je místní čas Europe/Prague).
-- Trénink bez platného času se uzavře na konci svého dne.
create or replace function public.response_deadline(d date, t text) returns timestamptz
language sql stable set search_path = public as
$$ select case when t ~ '^\s*([01]?\d|2[0-3])[:.][0-5]\d'
              then ((d + to_timestamp(substring(t from '^\s*(\d{1,2}[:.]\d{2})'), 'HH24:MI')::time) at time zone 'Europe/Prague') - interval '30 minutes'
              else ((d + 1)::timestamp at time zone 'Europe/Prague') end $$;

-- Docházka: rodič smí měnit jen svou odpověď (response/reason/note/carpool), značku trenéra (state) nastaví jen trenér.
-- Výjimka: omluví-li rodič dítě z TRÉNINKU, zapíše se hráči automaticky „Omluven“ (důvod zůstane v reason/note);
-- vrátí-li odpověď na „přijde“, automatická omluva se zruší.
-- Odpověď u tréninku může rodič dát nebo změnit nejpozději 30 minut před začátkem (trenér může docházku měnit dál).
create or replace function public.attendance_guard() returns trigger
language plpgsql security definer set search_path = public as
$$ declare ev public.events; auto boolean := coalesce(current_setting('app.skip_guard', true), '') = '1'; begin
  new.updated_at := now();
  if (tg_op = 'INSERT' and new.response is not null) or (tg_op = 'UPDATE' and new.response is distinct from old.response) then
    if new.absence_id is not null then                               -- automaticky z omluvy na delší dobu: čas podání té omluvy
      select coalesce(ap.created_at, now()) into new.responded_at from public.absence_periods ap where ap.id = new.absence_id;
      new.responded_at := coalesce(new.responded_at, now());
    elsif not auto then
      new.responded_at := now();
    end if;
  elsif tg_op = 'UPDATE' then
    new.responded_at := old.responded_at;                            -- čas odpovědi nejde přepsat ručně
  end if;
  if tg_op = 'UPDATE' and new.response is distinct from old.response then new.absence_id := null; end if;   -- ruční změna odpovědi = už to není automatická omluva
  if public.app_role() = 'p' and not auto then
    if tg_op = 'INSERT' then new.state := null; else new.state := old.state; end if;
    select * into ev from public.events e where e.id = new.event_id;
    if ev.kind = 't' and now() >= public.response_deadline(ev.event_date, ev.time)
       and ((tg_op = 'INSERT' and (new.response is not null or new.reason is not null or new.note is not null))
         or (tg_op = 'UPDATE' and (new.response, new.reason, new.note) is distinct from (old.response, old.reason, old.note))) then
      raise exception 'Potvrzení účasti a omluvy se uzavírají 30 minut před začátkem tréninku. Napište prosím trenérovi.'
        using errcode = 'P0001';
    end if;
    if (tg_op = 'INSERT' or new.response is distinct from old.response) and ev.kind = 't' then
      if new.response = 'n' then new.state := 'O';
      elsif new.response = 'y' and tg_op = 'UPDATE' and old.response = 'n' and old.state = 'O' then new.state := null;
      end if;
    end if;
  end if;
  return new;
end $$;
drop trigger if exists attendance_guard on public.attendance;
create trigger attendance_guard before insert or update on public.attendance
  for each row execute function public.attendance_guard();

-- Zpětně: už existující omluvy rodičů z tréninků dostanou značku „Omluven“
update public.attendance a set state = 'O'
  from public.events e where e.id = a.event_id and e.kind = 't' and a.response = 'n' and a.state is null;

-- Nominace zápasu: trenér ji potvrdí (uzavře) → hráče už nelze měnit, dokud ji znovu neotevře
alter table public.events add column if not exists nom_closed boolean not null default false;

create or replace function public.nominations_guard() returns trigger
language plpgsql security definer set search_path = public as
$$ declare eid bigint; begin
  if pg_trigger_depth() > 1 then return coalesce(new, old); end if;      -- kaskádní mazání (smazání hráče / zápasu)
  eid := coalesce(new.event_id, old.event_id);
  if exists (select 1 from public.events e where e.id = eid and e.nom_closed) then
    raise exception 'Nominace je uzavřena – nejdřív ji znovu otevřete.';
  end if;
  return coalesce(new, old);
end $$;
drop trigger if exists nominations_guard on public.nominations;
create trigger nominations_guard before insert or update or delete on public.nominations
  for each row execute function public.nominations_guard();

-- Nová rezervace v rozvrhu hned vytvoří trénink v zobrazovaném týdnu (pondělí týdne podle dneška + 2 dny, jako v aplikaci)
create or replace function public.plan_after_insert() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  perform public.sync_plan_events(date_trunc('week', (now() at time zone 'Europe/Prague')::date + 2)::date);
  return new;
end $$;
drop trigger if exists plan_after_insert on public.plan;
create trigger plan_after_insert after insert on public.plan
  for each row execute function public.plan_after_insert();

-- Zrušení rezervace v rozvrhu smaže i tréninky, které z ní vznikly (od dneška dál)
create or replace function public.plan_before_delete() returns trigger
language plpgsql security definer set search_path = public as
$$ begin delete from public.events where plan_id = old.id and event_date >= current_date; return old; end $$;
drop trigger if exists plan_before_delete on public.plan;
create trigger plan_before_delete before delete on public.plan
  for each row execute function public.plan_before_delete();

-- Role "trenér" musí mít kategorii
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in ('p','c','v','a','s'));
alter table public.profiles drop constraint if exists profiles_coach_team;
alter table public.profiles add constraint profiles_coach_team check (role <> 'c' or team is not null);


-- ---------------------------------------------------------------------
-- 4. ROW LEVEL SECURITY
-- ---------------------------------------------------------------------
do $$ declare t text; begin
  foreach t in array array['profiles','players','player_coach','parent_players','pay_items','player_payments',
    'events','results','attendance','coach_attendance','nominations','notes','plan','chat_messages',
    'club_messages','notifications','notification_reads','read_state','teams','settings','app_config','push_subscriptions','direct_messages']
  loop execute format('alter table public.%I enable row level security', t); end loop;
end $$;

-- Smaž staré verze pravidel (skript je opakovatelný)
do $$ declare r record; begin
  for r in select schemaname, tablename, policyname from pg_policies where schemaname = 'public' loop
    execute format('drop policy %I on %I.%I', r.policyname, r.schemaname, r.tablename);
  end loop;
end $$;

-- Pozn. k rychlosti: auth.uid() a funkce bez parametrů (is_mgmt, app_role…) jsou v pravidlech zabalené do (select …),
-- takže je databáze spočítá jednou za dotaz, ne pro každý řádek. Čtení a zápis mají oddělená pravidla
-- (insert / update / delete), aby se u čtení nevyhodnocovala dvě pravidla zároveň.
create or replace function pg_temp.write_policies(tbl text, pre text, expr text) returns void
language plpgsql as
$$ begin
  execute format('create policy %I on public.%I for insert to authenticated with check (%s)', pre || '_insert', tbl, expr);
  execute format('create policy %I on public.%I for update to authenticated using (%s) with check (%s)', pre || '_update', tbl, expr, expr);
  execute format('create policy %I on public.%I for delete to authenticated using (%s)', pre || '_delete', tbl, expr);
end $$;

-- profiles: každý vidí sebe, vedení vidí a upravuje všechny (zakládání/mazání jen přes Edge Function)
create policy profiles_select on public.profiles for select to authenticated using (id = (select auth.uid()) or (select public.is_mgmt()) or (select public.is_head()) or public.coach_sees_parent(id));
create policy profiles_update on public.profiles for update to authenticated using ((select public.is_mgmt())) with check ((select public.is_mgmt()));

-- kategorie a nastavení: čtou všichni přihlášení, píše vedení; app_config nemá žádné pravidlo (čtou jen databázové funkce)
create policy teams_select    on public.teams    for select to authenticated using (true);
select pg_temp.write_policies('teams', 'teams', '(select public.is_mgmt())');
create policy settings_select on public.settings for select to authenticated using (true);
select pg_temp.write_policies('settings', 'settings', '(select public.is_mgmt())');
create policy push_own        on public.push_subscriptions for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- players
-- Pozn.: podmínky jsou zapsané přímo nad sloupci řádku (ne přes funkci can_see_player), aby šel hráč
-- hned po vložení vrátit přes RETURNING – funkce by právě vložený řádek ještě neviděla.
create policy players_select on public.players for select to authenticated using (
  (select public.is_mgmt()) or (select public.is_head())
  or ((select public.app_role()) = 'c' and team = (select public.app_team()))
  or exists (select 1 from public.parent_players pp where pp.player_id = players.id and pp.parent_id = (select auth.uid())));
select pg_temp.write_policies('players', 'players', '(select public.is_mgmt()) or ((select public.app_role()) = ''c'' and team = (select public.app_team()))');

-- soukromá poznámka trenéra: jen trenér kategorie a vedení
create policy pcoach_all on public.player_coach for all to authenticated
  using (public.can_edit_player(player_id)) with check (public.can_edit_player(player_id));
create policy pcoach_head on public.player_coach for select to authenticated using ((select public.is_head()));   -- šéftrenér jen čte

-- parent_players: vedení spravuje, rodič vidí své;
-- trenér přiřazuje děti ze své kategorie rodičům, které založil (nebo kteří už mají dítě v jeho týmu)
create policy pp_select on public.parent_players for select to authenticated using (parent_id = (select auth.uid()) or (select public.is_mgmt()) or (select public.is_head()) or public.can_edit_player(player_id));
create policy pp_insert on public.parent_players for insert to authenticated with check ((select public.is_mgmt()) or public.coach_can_link(parent_id, player_id));
create policy pp_update on public.parent_players for update to authenticated using ((select public.is_mgmt())) with check ((select public.is_mgmt()));
create policy pp_delete on public.parent_players for delete to authenticated using ((select public.is_mgmt()) or public.coach_can_link(parent_id, player_id));

-- platby
create policy payitems_select on public.pay_items for select to authenticated using (true);
select pg_temp.write_policies('pay_items', 'payitems', '(select public.is_mgmt())');
create policy ppay_select on public.player_payments for select to authenticated using (public.can_see_player(player_id));
select pg_temp.write_policies('player_payments', 'ppay', '(select public.is_mgmt())');

-- události a výsledky (čtení událostí je v doplňcích verze 4 – vidí je i zastupující trenér)
select pg_temp.write_policies('events', 'events', '(select public.is_mgmt()) or ((select public.app_role()) = ''c'' and team = (select public.app_team()))');
create policy results_select on public.results for select to authenticated using (public.can_see_team(team));
select pg_temp.write_policies('results', 'results', '(select public.is_mgmt()) or ((select public.app_role()) = ''c'' and team = (select public.app_team()))');

-- docházka: čtení kdo vidí hráče; zápis rodič (své dítě) / trenér (svůj tým) / vedení
create policy att_select on public.attendance for select to authenticated using (public.can_see_player(player_id));
create policy att_insert on public.attendance for insert to authenticated with check (public.can_see_player(player_id) and not (select public.is_head()));   -- šéftrenér docházku jen čte
create policy att_update on public.attendance for update to authenticated using (public.can_see_player(player_id) and not (select public.is_head())) with check (public.can_see_player(player_id) and not (select public.is_head()));

-- Je uživatel správce? (security definer: rodiče a trenéři profil správce jinak nevidí)
create or replace function public.is_admin_user(uid uuid) returns boolean
language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.profiles where id = uid and role = 'a') $$;
create policy catt_select on public.coach_attendance for select to authenticated using (
  coach_id = (select auth.uid())
  or (not public.is_admin_user(coach_id)                                -- účast správce vidí jen on sám
      and ((select public.is_mgmt())
           or exists (select 1 from public.events e where e.id = event_id and public.can_see_team(e.team)))));   -- rodiče a trenéři vidí, kdo z trenérů přijde
select pg_temp.write_policies('coach_attendance', 'catt', '(select public.is_mgmt()) or (coach_id = (select auth.uid()) and (select public.app_role()) in (''c'',''a''))');

create policy nom_select on public.nominations for select to authenticated using (public.can_see_player(player_id));
select pg_temp.write_policies('nominations', 'nom', 'public.can_edit_player(player_id)');

-- trenérský deník: pravidla jsou v doplňcích verze 4 (rodič vidí poznámky, které mu trenér zpřístupní)

-- plánovač (rozvrh hřišť): čtení vedení + trenéři, zápis vedení
create policy plan_select on public.plan for select to authenticated using ((select public.app_role()) in ('v','a','c','s'));
select pg_temp.write_policies('plan', 'plan', '(select public.is_mgmt())');

-- chat: jen členové kategorie
create policy chat_select on public.chat_messages for select to authenticated using (public.can_chat(team));
create policy chat_insert on public.chat_messages for insert to authenticated with check (public.can_chat(team));

-- zprávy vedení
create policy club_select on public.club_messages for select to authenticated using (
  (select public.is_mgmt()) or kind = 'all'
  or (kind = 'trainers' and (select public.app_role()) in ('c','s'))
  or (kind = 'user' and recipient_id = (select auth.uid())));
create policy club_insert on public.club_messages for insert to authenticated with check ((select public.is_mgmt()));

-- soukromé zprávy
create policy dm_select on public.direct_messages for select to authenticated using (from_id = (select auth.uid()) or to_id = (select auth.uid()));
create policy dm_insert on public.direct_messages for insert to authenticated with check (from_id = (select auth.uid()) and public.dm_can_send((select auth.uid()), to_id));

-- notifikace
create policy notif_select on public.notifications for select to authenticated using (public.notif_visible(aud, to_user, team, kid)
  or (aud in ('C','V','H') and public.head_wants((select auth.uid()), team, kind)));
create policy notif_insert on public.notifications for insert to authenticated with check (
  by_user = (select auth.uid()) and (
    (select public.is_mgmt())
    or ((select public.app_role()) = 'c' and aud in ('P','K','V') and (aud <> 'P' or team = (select public.app_team())))
    or ((select public.app_role()) = 'p' and aud = 'C' and public.parent_has_team(team))));
create policy nread_select on public.notification_reads for select to authenticated using (user_id = (select auth.uid()));
create policy nread_insert on public.notification_reads for insert to authenticated with check (user_id = (select auth.uid()));

create policy rs_all on public.read_state for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));



-- ---------------------------------------------------------------------
-- Nastavení uživatele (upozornění) a stálá absence hráčů
-- ---------------------------------------------------------------------
create table if not exists public.user_prefs (
  user_id uuid primary key default auth.uid() references public.profiles(id) on delete cascade,
  notif   jsonb not null default '{}'::jsonb          -- např. {"all":true,"chat":false} – false = nechci upozornění
);
alter table public.user_prefs enable row level security;
create policy prefs_own on public.user_prefs for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Druh upozornění (pro nastavení): dm soukromé zprávy · club zprávy vedení · chat týmu · pay platby · ev tréninky a zápasy
create or replace function public.notif_cat(t text, s text) returns text
language sql immutable set search_path = public as
$$ select case when s = 'dm' then 'dm' when s = 'club' then 'club' when t = 'chat' then 'chat'
               when t = 'pay' then 'pay' when t in ('cal', 'att') then 'ev' else 'other' end $$;

-- Stálá absence: hráč, který pravidelně nemůže v určitý den (0 = pondělí … 6 = neděle). Tréninky v ten den dostanou „Omluven“.
create table if not exists public.player_absence (
  player_id  uuid     not null references public.players(id) on delete cascade,
  weekday    smallint not null check (weekday between 0 and 6),
  created_by uuid default auth.uid(),
  primary key (player_id, weekday)
);
alter table public.player_absence enable row level security;
create policy pabs_select on public.player_absence for select to authenticated using (public.can_see_player(player_id));
select pg_temp.write_policies('player_absence', 'pabs', '(select public.is_mgmt()) or ((select public.app_role()) = ''c'' and exists (select 1 from public.players p where p.id = player_id and p.team = (select public.app_team())))');

-- Nový trénink → hráčům se stálou absencí v ten den se předvyplní „Omluven“ (trenér to může opravit)
create or replace function public.events_apply_absence() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  perform set_config('app.skip_guard', '1', true);
  if new.kind = 't' then
    insert into public.attendance (event_id, player_id, state)
      select new.id, pa.player_id, 'O' from public.player_absence pa join public.players pl on pl.id = pa.player_id
       where pl.team = new.team and pa.weekday = extract(isodow from new.event_date)::int - 1
      on conflict (event_id, player_id) do nothing;
  end if;
  if not new.cancelled then                                          -- omluva na delší dobu (trénink i zápas)
    insert into public.attendance (event_id, player_id, state, response, reason, note, absence_id)
      select new.id, ap.player_id, case when new.kind = 't' then 'O' end, 'n', ap.reason, public.aper_note(ap.date_to, ap.note), ap.id
        from public.absence_periods ap join public.players pl on pl.id = ap.player_id
       where pl.team = new.team and new.event_date between ap.date_from and ap.date_to
      on conflict (event_id, player_id) do update
        set response = 'n', reason = excluded.reason, note = excluded.note, absence_id = excluded.absence_id,
            state = coalesce(public.attendance.state, excluded.state)
        where public.attendance.response is null;
  end if;
  return new;
end $$;
drop trigger if exists events_apply_absence on public.events;
create trigger events_apply_absence after insert on public.events for each row execute function public.events_apply_absence();

-- Jednorázově (idempotentně): stálá absence se doplní i do už vytvořených tréninků od dneška dál
insert into public.attendance (event_id, player_id, state)
  select e.id, pa.player_id, 'O'
    from public.events e
    join public.players pl on pl.team = e.team
    join public.player_absence pa on pa.player_id = pl.id and pa.weekday = extract(isodow from e.event_date)::int - 1
   where e.kind = 't' and not e.cancelled and e.event_date >= current_date
  on conflict (event_id, player_id) do nothing;

-- Nastavení / zrušení stálé absence se propíše do budoucích tréninků (ručně upravené záznamy se nemění)
create or replace function public.pabs_after_change() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  perform set_config('app.skip_guard', '1', true);
  if tg_op = 'INSERT' then
    insert into public.attendance (event_id, player_id, state)
      select e.id, new.player_id, 'O' from public.events e join public.players pl on pl.id = new.player_id and pl.team = e.team
       where e.kind = 't' and not e.cancelled and e.event_date >= current_date and extract(isodow from e.event_date)::int - 1 = new.weekday
      on conflict (event_id, player_id) do nothing;
    return new;
  end if;
  delete from public.attendance a using public.events e
   where a.event_id = e.id and a.player_id = old.player_id and e.kind = 't' and e.event_date >= current_date
     and extract(isodow from e.event_date)::int - 1 = old.weekday and a.state = 'O' and a.response is null and a.reason is null and a.note is null;
  return old;
end $$;
drop trigger if exists pabs_after_change on public.player_absence;
create trigger pabs_after_change after insert or delete on public.player_absence for each row execute function public.pabs_after_change();

-- Omluva na delší dobu (od–do): všechny tréninky a zápasy hráče v tomto období dostanou odpověď „nemůže“ + důvod,
-- u tréninků navíc značku „Omluven“. Vkládá rodič svého dítěte, trenér své kategorie, vedení kohokoli.
create table if not exists public.absence_periods (
  id         bigint generated always as identity primary key,
  player_id  uuid not null references public.players(id) on delete cascade,
  date_from  date not null,
  date_to    date not null,
  reason     text not null default '',
  note       text,
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  check (date_to >= date_from and date_to - date_from <= 366)
);
create index if not exists absence_periods_player_idx on public.absence_periods (player_id);
alter table public.absence_periods enable row level security;
drop policy if exists aper_select on public.absence_periods;
create policy aper_select on public.absence_periods for select to authenticated using (public.can_see_player(player_id));
drop policy if exists aper_insert on public.absence_periods;
create policy aper_insert on public.absence_periods for insert to authenticated with check (
  (select public.is_mgmt())
  or ((select public.app_role()) = 'c' and exists (select 1 from public.players p where p.id = player_id and p.team = (select public.app_team())))
  or ((select public.app_role()) = 'p' and exists (select 1 from public.parent_players pp where pp.parent_id = (select auth.uid()) and pp.player_id = absence_periods.player_id)));
drop policy if exists aper_delete on public.absence_periods;
create policy aper_delete on public.absence_periods for delete to authenticated using (
  (select public.is_mgmt())
  or ((select public.app_role()) = 'c' and exists (select 1 from public.players p where p.id = player_id and p.team = (select public.app_team())))
  or ((select public.app_role()) = 'p' and exists (select 1 from public.parent_players pp where pp.parent_id = (select auth.uid()) and pp.player_id = absence_periods.player_id)));

alter table public.attendance add column if not exists absence_id bigint references public.absence_periods(id) on delete set null;

-- Text poznámky u automatické omluvy
create or replace function public.aper_note(d date, n text) returns text
language sql immutable set search_path = public as
$$ select 'Omluva na delší dobu do ' || to_char(d, 'FMDD. FMMM.') || coalesce(' – ' || nullif(btrim(n), ''), '') $$;

-- Nová omluva → propíše se do už existujících budoucích událostí (ruční odpovědi se nepřepisují)
create or replace function public.aper_after_insert() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  perform set_config('app.skip_guard', '1', true);
  insert into public.attendance (event_id, player_id, state, response, reason, note, absence_id)
    select e.id, new.player_id, case when e.kind = 't' then 'O' end, 'n', new.reason, public.aper_note(new.date_to, new.note), new.id
      from public.events e join public.players pl on pl.id = new.player_id and pl.team = e.team
     where not e.cancelled and e.event_date between greatest(new.date_from, current_date) and new.date_to
       and not (e.kind = 't' and public.app_role() = 'p' and now() >= public.response_deadline(e.event_date, e.time))   -- po uzávěrce rodič trénink neomluví
    on conflict (event_id, player_id) do update
      set response = 'n', reason = excluded.reason, note = excluded.note, absence_id = excluded.absence_id,
          state = coalesce(public.attendance.state, excluded.state)
      where public.attendance.response is null;
  return new;
end $$;
drop trigger if exists aper_after_insert on public.absence_periods;
create trigger aper_after_insert after insert on public.absence_periods for each row execute function public.aper_after_insert();

-- Zrušená omluva → zmizí jen to, co vzniklo automaticky a nikdo to neupravil
create or replace function public.aper_before_delete() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  perform set_config('app.skip_guard', '1', true);
  delete from public.attendance where absence_id = old.id and response = 'n' and (state is null or state = 'O');
  return old;
end $$;
drop trigger if exists aper_before_delete on public.absence_periods;
create trigger aper_before_delete before delete on public.absence_periods for each row execute function public.aper_before_delete();

-- Odkaz na kalendář (ICS): každý uživatel má vlastní tajný token, odkaz lze kdykoli vyměnit
create table if not exists public.calendar_tokens (
  user_id uuid primary key default auth.uid() references public.profiles(id) on delete cascade,
  token   uuid not null unique default gen_random_uuid()
);
alter table public.calendar_tokens enable row level security;
drop policy if exists caltok_own on public.calendar_tokens;
create policy caltok_own on public.calendar_tokens for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));


-- Dosavadní docházka trenérů (z importu): uloží vedení, trenér jen sobě
alter table public.profiles add column if not exists att_present int not null default 0;
alter table public.profiles add column if not exists att_total   int not null default 0;
create or replace function public.set_coach_baseline(cid uuid, pres int, tot int) returns void
language plpgsql security definer set search_path = public as
$$ begin
  if not (public.is_mgmt() or (cid = auth.uid() and public.app_role() in ('c','a'))) then raise exception 'Nemáte oprávnění'; end if;
  if pres < 0 or tot < pres then raise exception 'Neplatné hodnoty'; end if;
  update public.profiles set att_present = pres, att_total = tot where id = cid and role in ('c','a');
end $$;

-- =====================================================================
-- Doplňky (verze 4)
-- =====================================================================

-- Indexy pro cizí klíče (rychlejší mazání a spojování tabulek)
create index if not exists attendance_absence_idx        on public.attendance(absence_id);
create index if not exists attendance_player_idx         on public.attendance(player_id);
create index if not exists chat_messages_sender_idx      on public.chat_messages(sender_id);
create index if not exists club_messages_recipient_idx   on public.club_messages(recipient_id);
create index if not exists club_messages_sender_idx      on public.club_messages(sender_id);
create index if not exists coach_attendance_coach_idx    on public.coach_attendance(coach_id);
create index if not exists nominations_player_idx        on public.nominations(player_id);
create index if not exists notes_player_idx              on public.notes(player_id);
create index if not exists notification_reads_user_idx   on public.notification_reads(user_id);
create index if not exists notifications_by_user_idx     on public.notifications(by_user);
create index if not exists notifications_to_user_idx     on public.notifications(to_user);
create index if not exists parent_players_player_idx     on public.parent_players(player_id);
create index if not exists player_payments_item_idx      on public.player_payments(item_id);
create index if not exists profiles_created_by_idx       on public.profiles(created_by);
create index if not exists push_subscriptions_user_idx   on public.push_subscriptions(user_id);

-- Nové sloupce událostí: co s sebou, turnaj (+ umístění), zastupující trenér, odeslaný souhrn před tréninkem
alter table public.events add column if not exists bring        text not null default '';
alter table public.events add column if not exists tour         boolean not null default false;
alter table public.events add column if not exists placement    text not null default '';
alter table public.events add column if not exists sub_coach    uuid references public.profiles(id) on delete set null;
alter table public.events add column if not exists summary_sent boolean not null default false;
alter table public.events add column if not exists meet_place   text not null default '';     -- místo srazu u zápasu (čas srazu je ve sloupci meet, např. 9:15)
alter table public.events add column if not exists finished     boolean not null default false; -- zápas ukončen: trenér potvrdil docházku (a výsledek)
alter table public.events add column if not exists lineup       jsonb not null default '[]';   -- kdo zápas hrál (jména) – vidí i rodiče, kteří docházku spoluhráčů nevidí
alter table public.events add column if not exists weather      boolean not null default true;  -- zápas / turnaj: ukazovat předpověď počasí (trenér může vypnout)
-- Akce, které založil správce, nemají jako trenéra uvádět „Správce“
update public.events e set coach = '' from public.profiles p where p.role = 'a' and e.coach <> '' and e.coach = p.name;
create index if not exists events_sub_coach_idx on public.events(sub_coach);
alter table public.results add column if not exists event_id bigint references public.events(id) on delete set null;   -- zápas / turnaj, ke kterému výsledek patří
create index if not exists results_event_idx on public.results(event_id);

-- Události vidí i zastupující trenér z jiné kategorie
drop policy if exists events_select on public.events;
create policy events_select on public.events for select to authenticated using (public.can_see_team(team) or sub_coach = (select auth.uid()));

-- Zástup oznámí databáze zastupujícímu trenérovi
create or replace function public.events_sub_notify() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  if new.sub_coach is not null and new.sub_coach is distinct from old.sub_coach then
    insert into public.notifications (aud, to_user, team, text, tab, by_user)
    values ('U', new.sub_coach, new.team, '🙋 Zastupujete: ' || case when new.kind = 't' then 'trénink ' else 'zápas ' end || new.team || ' ' ||
            to_char(new.event_date, 'FMDD. FMMM.') || ' v ' || new.time, 'att', auth.uid());
  end if;
  return new;
end $$;
drop trigger if exists events_sub_notify on public.events;
create trigger events_sub_notify after update of sub_coach on public.events for each row execute function public.events_sub_notify();

-- Zastupující trenér: hráči akce a zápis docházky (hráče jiné kategorie jinak nevidí)
create or replace function public.sub_event_players(eid bigint) returns table (id uuid, short_name text, full_name text, state text, response text, reason text)
language sql stable security definer set search_path = public as
$$ select pl.id, pl.short_name, pl.full_name, a.state, a.response, a.reason
     from public.events e join public.players pl on pl.team = e.team
     left join public.attendance a on a.event_id = e.id and a.player_id = pl.id
    where e.id = eid and e.sub_coach = auth.uid()
    order by pl.short_name $$;

create or replace function public.sub_mark(eid bigint, pid uuid, st text) returns void
language plpgsql security definer set search_path = public as
$$ begin
  if not exists (select 1 from public.events e join public.players pl on pl.team = e.team
                  where e.id = eid and pl.id = pid and e.sub_coach = auth.uid()) then
    raise exception 'Docházku smí zapsat jen zastupující trenér.';
  end if;
  if st is not null and st not in ('P','O','N') then raise exception 'Neplatná značka.'; end if;
  insert into public.attendance (event_id, player_id, state) values (eid, pid, st)
    on conflict (event_id, player_id) do update set state = excluded.state;
end $$;

-- Rodič upraví kontakty a zdravotní údaje svého dítěte; trenéři kategorie dostanou upozornění
create or replace function public.parent_update_kid(pid uuid, p_parents jsonb, p_allergies text, p_limitations text) returns void
language plpgsql security definer set search_path = public as
$$ declare pl public.players; par jsonb; begin
  if not exists (select 1 from public.parent_players where parent_id = auth.uid() and player_id = pid) then
    raise exception 'Údaje smí upravit jen rodič dítěte.';
  end if;
  if jsonb_typeof(p_parents) is distinct from 'array' or jsonb_array_length(p_parents) not between 1 and 4 then raise exception 'Neplatné kontakty.'; end if;
  select jsonb_agg(jsonb_build_object('n', left(btrim(coalesce(e ->> 'n', '')), 80), 'ph', left(btrim(coalesce(e ->> 'ph', '')), 40),
                                      'em', left(btrim(coalesce(e ->> 'em', '')), 120)))
    into par from jsonb_array_elements(p_parents) e;
  update public.players set parents = par, allergies = left(btrim(coalesce(p_allergies, '')), 500),
                            limitations = left(btrim(coalesce(p_limitations, '')), 500)
   where id = pid returning * into pl;
  insert into public.notifications (aud, team, kid, text, tab, by_user)
  values ('C', pl.team, pl.short_name, '✏️ Rodič upravil kontakty / zdravotní údaje: ' || pl.full_name, 'ros', auth.uid());
end $$;

-- Spolujízda: kdo u akce nabízí / hledá odvoz (jméno rodiče kvůli domluvě přes zprávy)
create or replace function public.event_carpool(eid bigint) returns table (kid text, carpool text, parent_id uuid, parent_name text)
language sql stable security definer set search_path = public as
$$ select pl.short_name, a.carpool, pp.parent_id, pr.name
     from public.events e
     join public.attendance a on a.event_id = e.id and coalesce(a.carpool, '') <> ''
     join public.players pl on pl.id = a.player_id
     join public.parent_players pp on pp.player_id = pl.id
     join public.profiles pr on pr.id = pp.parent_id
    where e.id = eid and (public.can_see_team(e.team) or e.sub_coach = auth.uid())
    order by a.carpool, pl.short_name, pr.name $$;

-- Trenérský deník: poznámku může trenér zpřístupnit rodiči (sdílená) a nastavit připomínku
alter table public.notes add column if not exists shared    boolean not null default false;
alter table public.notes add column if not exists remind_on date;
alter table public.notes add column if not exists done      boolean not null default false;
drop policy if exists notes_select on public.notes;
create policy notes_select on public.notes for select to authenticated using (
  (select public.is_admin()) or (select public.is_head())
  or ((select public.app_role()) = 'c' and exists (select 1 from public.players pl where pl.id = player_id and pl.team = (select public.app_team())))
  or (shared and exists (select 1 from public.parent_players pp where pp.player_id = notes.player_id and pp.parent_id = (select auth.uid()))));
drop policy if exists notes_insert on public.notes;
drop policy if exists notes_update on public.notes;
drop policy if exists notes_delete on public.notes;
select pg_temp.write_policies('notes', 'notes', '(select public.is_admin()) or ((select public.app_role()) = ''c'' and exists (select 1 from public.players pl where pl.id = player_id and pl.team = (select public.app_team())))');

-- Připomínky z deníku: ráno pošle autorovi upozornění
create or replace function public.note_reminders() returns int
language plpgsql security definer set search_path = public as
$$ declare n int; begin
  insert into public.notifications (aud, to_user, text, tab, by_user)
    select 'U', nt.author_id, '⏰ Připomínka – ' || pl.short_name || ': ' || left(nt.body, 80), 'no', null
      from public.notes nt join public.players pl on pl.id = nt.player_id
     where nt.remind_on = (now() at time zone 'Europe/Prague')::date and not nt.done and nt.author_id is not null;
  get diagnostics n = row_count;
  return n;
end $$;

-- Místa (hřiště, haly, hřiště soupeřů) s adresou pro navigaci
create table if not exists public.venues (
  id      bigint generated always as identity primary key,
  name    text not null unique check (length(btrim(name)) between 1 and 80),
  address text not null default '' check (length(address) <= 200)
);
insert into public.venues (name, address) values
  ('Hřiště A', 'Gajdošova 2287/31, 702 00 Ostrava'), ('Hřiště B – Umělka', 'Gajdošova 2287/31, 702 00 Ostrava'),
  ('Hřiště C – Loučka', 'Gajdošova 2287/31, 702 00 Ostrava'), ('Hala', '')
  on conflict (name) do nothing;
alter table public.venues enable row level security;
drop policy if exists venues_select on public.venues;
create policy venues_select on public.venues for select to authenticated using (true);
drop policy if exists venues_insert on public.venues;
create policy venues_insert on public.venues for insert to authenticated with check ((select public.app_role()) in ('c','v','a'));
drop policy if exists venues_update on public.venues;
create policy venues_update on public.venues for update to authenticated using ((select public.app_role()) in ('c','v','a')) with check ((select public.app_role()) in ('c','v','a'));
drop policy if exists venues_delete on public.venues;
create policy venues_delete on public.venues for delete to authenticated using ((select public.is_mgmt()));

-- Plán tréninku (náplň konkrétního tréninku) a šablony plánů trenérů kategorie
create table if not exists public.event_plans (
  event_id   bigint primary key references public.events(id) on delete cascade,
  body       text not null default '' check (length(body) <= 4000),
  updated_by uuid default auth.uid() references public.profiles(id) on delete set null,
  updated_at timestamptz not null default now()
);
create index if not exists event_plans_updated_by_idx on public.event_plans(updated_by);
create table if not exists public.training_templates (
  id         bigint generated always as identity primary key,
  team       text not null,
  name       text not null check (length(btrim(name)) between 1 and 80),
  body       text not null default '' check (length(body) <= 4000),
  created_by uuid default auth.uid() references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create index if not exists training_templates_team_idx on public.training_templates(team);
create index if not exists training_templates_created_by_idx on public.training_templates(created_by);
create or replace function public.coach_of_event(eid bigint) returns boolean
language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.events e where e.id = eid and (public.is_mgmt()
     or (public.app_role() = 'c' and e.team = public.app_team()) or e.sub_coach = auth.uid())) $$;
alter table public.event_plans enable row level security;
alter table public.training_templates enable row level security;
drop policy if exists eplan_all on public.event_plans;
create policy eplan_all on public.event_plans for all to authenticated using (public.coach_of_event(event_id)) with check (public.coach_of_event(event_id));
drop policy if exists eplan_head on public.event_plans;
create policy eplan_head on public.event_plans for select to authenticated using ((select public.is_head()));   -- šéftrenér plány tréninků jen čte
drop policy if exists ttpl_all on public.training_templates;
create policy ttpl_all on public.training_templates for all to authenticated
  using ((select public.is_mgmt()) or ((select public.app_role()) = 'c' and team = (select public.app_team())))
  with check ((select public.is_mgmt()) or ((select public.app_role()) = 'c' and team = (select public.app_team())));
drop policy if exists ttpl_head on public.training_templates;
create policy ttpl_head on public.training_templates for select to authenticated using ((select public.is_head()));

-- Diskuse u tréninku / zápasu (vidí ji, kdo vidí akci)
create table if not exists public.event_comments (
  id          bigint generated always as identity primary key,
  event_id    bigint not null references public.events(id) on delete cascade,
  sender_id   uuid default auth.uid() references public.profiles(id) on delete set null,
  sender_name text not null default '',
  sender_role text not null default '',
  body        text not null check (length(btrim(body)) between 1 and 1000),
  created_at  timestamptz not null default now()
);
create index if not exists event_comments_event_idx  on public.event_comments(event_id, id);
create index if not exists event_comments_sender_idx on public.event_comments(sender_id);
create or replace function public.can_see_event(eid bigint) returns boolean
language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.events e where e.id = eid and (public.can_see_team(e.team) or e.sub_coach = auth.uid())) $$;
alter table public.event_comments enable row level security;
drop policy if exists ecom_select on public.event_comments;
create policy ecom_select on public.event_comments for select to authenticated using (public.can_see_event(event_id));
drop policy if exists ecom_insert on public.event_comments;
create policy ecom_insert on public.event_comments for insert to authenticated with check (public.can_see_event(event_id));
drop policy if exists ecom_delete on public.event_comments;
create policy ecom_delete on public.event_comments for delete to authenticated using (sender_id = (select auth.uid()) or (select public.is_mgmt()));

create or replace function public.ecom_before_insert() returns trigger
language plpgsql security definer set search_path = public as
$$ declare p public.profiles; begin
  select * into p from public.profiles where id = auth.uid();
  new.sender_id := auth.uid(); new.sender_name := coalesce(p.name, '');
  new.sender_role := case p.role when 'p' then 'Rodič' when 'c' then 'Trenér' when 's' then 'Šéftrenér' when 'a' then 'Správce' else 'Vedení' end;
  return new;
end $$;
drop trigger if exists ecom_before_insert on public.event_comments;
create trigger ecom_before_insert before insert on public.event_comments for each row execute function public.ecom_before_insert();

-- Nový komentář: píše-li rodič → trenérům kategorie, píše-li trenér / vedení → rodičům kategorie
create or replace function public.ecom_after_insert() returns trigger
language plpgsql security definer set search_path = public as
$$ declare e public.events; t text; begin
  select * into e from public.events where id = new.event_id;
  t := '💬 ' || new.sender_name || ' (' || case when e.kind = 't' then 'trénink ' else 'zápas ' end || to_char(e.event_date, 'FMDD. FMMM.') || '): '
       || left(new.body, 80) || case when length(new.body) > 80 then '…' else '' end;
  if new.sender_role = 'Rodič' then
    insert into public.notifications (aud, team, text, tab, sub, by_user) values ('C', e.team, t, 'att', 'ecom', new.sender_id);
  else
    insert into public.notifications (aud, team, text, tab, sub, by_user) values ('P', e.team, t, 'cal', 'ecom', new.sender_id);
  end if;
  return new;
end $$;
drop trigger if exists ecom_after_insert on public.event_comments;
create trigger ecom_after_insert after insert on public.event_comments for each row execute function public.ecom_after_insert();

-- Souhrn pro trenéra hodinu před tréninkem (kolik přijde, kdo je omluven a proč, kdo neodpověděl)
create or replace function public.coach_pre_training_summary() returns int
language plpgsql security definer set search_path = public as
$$ declare e public.events; n int := 0; yes int; exc int; nr int; why text; loc timestamp := now() at time zone 'Europe/Prague'; t text; begin
  for e in select * from public.events
            where kind = 't' and not cancelled and not summary_sent and event_date = loc::date
              and time ~ '^\d{1,2}:\d{2}$'
              and (event_date + time::time) > loc and (event_date + time::time) <= loc + interval '60 minutes'
  loop
    select count(*) filter (where a.response = 'y' and coalesce(a.state, '') <> 'O'),
           count(*) filter (where a.response = 'n' or a.state = 'O'),
           count(*) filter (where a.response is null and a.state is null),
           string_agg(pl.short_name || coalesce(' – ' || nullif(a.reason, ''), ''), ', ' order by pl.short_name) filter (where a.response = 'n' or a.state = 'O')
      into yes, exc, nr, why
      from public.players pl left join public.attendance a on a.event_id = e.id and a.player_id = pl.id
     where pl.team = e.team;
    t := '📋 Trénink ' || e.team || ' v ' || e.time || ': přijde ' || yes || ', omluveno ' || exc || coalesce(' (' || why || ')', '')
         || ', bez odpovědi ' || nr;
    insert into public.notifications (aud, team, text, tab, sub, by_user) values ('C', e.team, left(t, 500), 'att', 'sum', null);
    if e.sub_coach is not null then
      insert into public.notifications (aud, to_user, team, text, tab, sub, by_user) values ('U', e.sub_coach, e.team, left(t, 500), 'att', 'sum', null);
    end if;
    update public.events set summary_sent = true where id = e.id;
    n := n + 1;
  end loop;
  return n;
end $$;

-- Noční klid: v nastavených hodinách (výchozí 22–7) se push neposílá hned, ale ráno jako jeden souhrn.
-- user_prefs.notif: "quiet": false = vypnuto, "qf" / "qt" = hodina od / do. Zvonek v aplikaci funguje pořád.
create table if not exists public.push_queue (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  text       text not null,
  created_at timestamptz not null default now()
);
create index if not exists push_queue_user_idx on public.push_queue(user_id);
alter table public.push_queue enable row level security;   -- žádné pravidlo: jen databázové funkce

create or replace function public.in_quiet(uid uuid) returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce(up.notif ->> 'quiet', 'true') <> 'false' and case
            when q.f = q.t then false
            when q.f < q.t then q.h >= q.f and q.h < q.t
            else q.h >= q.f or q.h < q.t end
     from (select 1) one
     left join public.user_prefs up on up.user_id = uid
     cross join lateral (select extract(hour from now() at time zone 'Europe/Prague')::int as h,
                                case when up.notif ->> 'qf' ~ '^\d{1,2}$' then (up.notif ->> 'qf')::int else 22 end as f,
                                case when up.notif ->> 'qt' ~ '^\d{1,2}$' then (up.notif ->> 'qt')::int else 7 end as t) q $$;

create or replace function public.flush_push_queue() returns int
language plpgsql security definer set search_path = public as
$$ declare url text; sec text; r record; n int := 0; begin
  select value into url from public.app_config where key = 'push_url';
  select value into sec from public.app_config where key = 'push_secret';
  delete from public.push_queue where created_at < now() - interval '2 days';
  if coalesce(url, '') = '' then return 0; end if;
  for r in select user_id, count(*) as c, max(id) as last_id, (array_agg(text order by id desc))[1] as last_text
             from public.push_queue group by user_id loop
    continue when public.in_quiet(r.user_id);
    perform net.http_post(url := url,
      headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', coalesce(sec, '')),
      body := jsonb_build_object('user_ids', array[r.user_id],
        'text', case when r.c = 1 then r.last_text else '🌙 Během nočního klidu přišlo ' || r.c || ' upozornění. Poslední: ' || left(r.last_text, 80) end));
    delete from public.push_queue where user_id = r.user_id and id <= r.last_id;
    n := n + 1;
  end loop;
  return n;
end $$;

-- Šablony rychlých zpráv (chat a soukromé zprávy)
alter table public.user_prefs add column if not exists templates jsonb not null default '[]'::jsonb;

-- Chyby v aplikaci (pro správce): zapisuje aplikace sama, čte vedení, maže správce; starší než 60 dní se mažou
create table if not exists public.client_errors (
  id         bigint generated always as identity primary key,
  user_id    uuid default auth.uid() references public.profiles(id) on delete set null,
  message    text not null check (length(message) <= 1000),
  source     text not null default '' check (length(source) <= 300),
  stack      text not null default '' check (length(stack) <= 4000),
  ua         text not null default '' check (length(ua) <= 300),
  version    text not null default '' check (length(version) <= 40),
  created_at timestamptz not null default now()
);
create index if not exists client_errors_user_idx on public.client_errors(user_id);
create index if not exists client_errors_created_idx on public.client_errors(created_at);
alter table public.client_errors enable row level security;
drop policy if exists cerr_insert on public.client_errors;
create policy cerr_insert on public.client_errors for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists cerr_select on public.client_errors;
create policy cerr_select on public.client_errors for select to authenticated using ((select public.is_mgmt()));
drop policy if exists cerr_delete on public.client_errors;
create policy cerr_delete on public.client_errors for delete to authenticated using ((select public.is_admin()));
create or replace function public.cerr_limit() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  if (select count(*) from public.client_errors where user_id = new.user_id and created_at > now() - interval '1 day') >= 50 then
    return null;                                                    -- víc než 50 chyb za den od jednoho uživatele se už neukládá
  end if;
  return new;
end $$;
drop trigger if exists cerr_limit on public.client_errors;
create trigger cerr_limit before insert on public.client_errors for each row execute function public.cerr_limit();

create or replace function public.purge_client_errors() returns int
language plpgsql security definer set search_path = public as
$$ declare n int; begin
  delete from public.client_errors where created_at < now() - interval '60 days';
  get diagnostics n = row_count;
  return n;
end $$;

-- Využití bezplatného tarifu (pro vedení): velikost databáze a úložiště fotek, počty záznamů
create or replace function public.usage_stats() returns jsonb
language plpgsql stable security definer set search_path = public as
$$ begin
  if not public.is_mgmt() then raise exception 'Nemáte oprávnění'; end if;
  return jsonb_build_object(
    'db_bytes',      pg_database_size(current_database()),
    'storage_bytes', (select coalesce(sum((metadata ->> 'size')::bigint), 0) from storage.objects),
    'storage_files', (select count(*) from storage.objects),
    'players',       (select count(*) from public.players),
    'users',         (select count(*) from public.profiles),
    'events',        (select count(*) from public.events),
    'attendance',    (select count(*) from public.attendance),
    'chat',          (select count(*) from public.chat_messages),
    'dm',            (select count(*) from public.direct_messages),
    'notifications', (select count(*) from public.notifications),
    'errors',        (select count(*) from public.client_errors));
end $$;

-- Udržení projektu v chodu: bezplatný projekt Supabase se po 7 dnech bez provozu uspí.
-- GitHub Action (.github/workflows/keepalive.yml) tuto funkci volá každé 3 dny. Nevrací žádná data.
create or replace function public.keepalive() returns text
language sql stable security definer set search_path = public as
$$ select coalesce((select 'ok' from public.teams limit 1), 'ok') $$;

-- Nastavení přihlašovací stránky (čte se ještě před přihlášením): veřejný klíč Cloudflare Turnstile
create or replace function public.login_config() returns jsonb
language sql stable security definer set search_path = public as
$$ select jsonb_build_object('turnstile', coalesce((select value from public.settings where key = 'turnstile_sitekey'), '')) $$;

-- Pravidelné úlohy (pg_cron, časy v UTC)
select cron.schedule('coach-summary',       '*/15 * * * *', 'select public.coach_pre_training_summary()');   -- souhrn hodinu před tréninkem
select cron.schedule('quiet-push-flush',    '*/15 * * * *', 'select public.flush_push_queue()');             -- souhrn po nočním klidu
select cron.schedule('note-reminders',      '0 5 * * *',    'select public.note_reminders()');               -- připomínky z deníku (6–7 h)
select cron.schedule('purge-client-errors', '30 2 * * *',   'select public.purge_client_errors()');


-- ---------------------------------------------------------------------
-- Čas tréninku od–do (11/2026)
-- ---------------------------------------------------------------------
-- Konec tréninku (čas od–do). Prázdný = neuvedený, kalendář pak počítá 90 minut.
alter table public.events add column if not exists time_end text not null default '';

-- Tréninky z rozvrhu hřišť dostanou i čas konce rezervace
create or replace function public.sync_plan_events(week_start date) returns int
language plpgsql security definer set search_path = public as
$$ declare n int; begin
  if week_start < current_date - 7 or week_start > current_date + 90 then raise exception 'week out of range'; end if;
  insert into public.events (kind, team, event_date, time, time_end, place, meet, coach, opponent, cancelled, plan_id, created_by)
  select 't', p.team, week_start + p.day,
         lpad((p.start_min / 60)::text, 2, '0') || ':' || lpad((p.start_min % 60)::text, 2, '0'),
         lpad((p.end_min / 60)::text, 2, '0') || ':' || lpad((p.end_min % 60)::text, 2, '0'),
         case p.field when 'Hala' then 'Hala' when 'B' then 'Hřiště B – Umělka' when 'C' then 'Hřiště C – Loučka' else 'Hřiště ' || p.field end,
         '15 min předem',
         coalesce((select pr.name from public.profiles pr where pr.role = 'c' and pr.team = p.team order by pr.created_at limit 1), ''),
         '', false, p.id, auth.uid()
    from public.plan p
   where not exists (select 1 from public.events e where e.plan_id = p.id and e.event_date = week_start + p.day)
     and not exists (select 1 from public.events_skip k where k.plan_id = p.id and k.event_date = week_start + p.day)
     and not exists (select 1 from public.events e where e.team = p.team and e.kind = 't' and e.event_date = week_start + p.day
                       and e.time = lpad((p.start_min / 60)::text, 2, '0') || ':' || lpad((p.start_min % 60)::text, 2, '0'))
  on conflict do nothing;
  get diagnostics n = row_count;
  return n;
end $$;

-- Už vytvořené tréninky z rozvrhu doplní o konec podle rezervace
update public.events e set time_end = lpad((p.end_min / 60)::text, 2, '0') || ':' || lpad((p.end_min % 60)::text, 2, '0')
  from public.plan p where e.plan_id = p.id and e.kind = 't' and e.time_end = '';

-- Reakce na zprávy v chatu (👍 / 👎): každý má u zprávy nejvýš jednu reakci, může ji změnit nebo zrušit.
-- Kategorii (team) a jméno doplní databáze ze zprávy a profilu, takže je nelze podvrhnout; vidí je, kdo vidí chat.
create table if not exists public.chat_reactions (
  message_id bigint not null references public.chat_messages(id) on delete cascade,   -- smazaná zpráva = smazané reakce
  user_id    uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  team       text not null default '',
  user_name  text not null default '',
  kind       smallint not null check (kind in (1, -1)),                                   -- 1 = 👍, -1 = 👎
  created_at timestamptz not null default now(),
  primary key (message_id, user_id)
);
create index if not exists chat_reactions_team_idx on public.chat_reactions(team, message_id);
create index if not exists chat_reactions_user_idx on public.chat_reactions(user_id);
create or replace function public.chat_react_before() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  new.user_id   := auth.uid();
  new.team      := coalesce((select m.team from public.chat_messages m where m.id = new.message_id), '');
  new.user_name := coalesce((select p.name from public.profiles p where p.id = auth.uid()), '');
  return new;
end $$;
drop trigger if exists chat_react_before on public.chat_reactions;
create trigger chat_react_before before insert or update on public.chat_reactions
  for each row execute function public.chat_react_before();
alter table public.chat_reactions enable row level security;
drop policy if exists creact_select on public.chat_reactions;
create policy creact_select on public.chat_reactions for select to authenticated using (public.can_chat(team));
drop policy if exists creact_insert on public.chat_reactions;
create policy creact_insert on public.chat_reactions for insert to authenticated with check (user_id = (select auth.uid()) and public.can_chat(team));
drop policy if exists creact_update on public.chat_reactions;
create policy creact_update on public.chat_reactions for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()) and public.can_chat(team));
drop policy if exists creact_delete on public.chat_reactions;
create policy creact_delete on public.chat_reactions for delete to authenticated using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------
-- Ankety v chatu kategorie (i v chatu trenérů 'T-U9'). Anketa je zpráva se sloupcem poll:
--   {"q": otázka, "o": ["možnost 1", "možnost 2", …], "m": 1 = jde vybrat víc možností, "x": 1 = anketa je ukončená}
-- Hlasy jsou v chat_poll_votes (kdo hlasoval, je vidět všem v chatu). Hlasuje se jen přes chat_poll_vote,
-- ukončit anketu smí autor, trenér kategorie a správce (chat_poll_close). Smazaná zpráva = smazané hlasy.
-- ---------------------------------------------------------------------
alter table public.chat_messages add column if not exists poll jsonb;

-- Anketa musí mít otázku a 2–10 různých neprázdných možností; jiné klíče nejsou povolené (aplikace je vkládá do stránky)
create or replace function public.chat_poll_check() returns trigger
language plpgsql security definer set search_path = public as
$$ declare o jsonb; n int; begin
  if new.poll is null then return new; end if;
  if tg_op = 'UPDATE' and old.poll is null then raise exception 'Neplatná anketa.'; end if;
  if jsonb_typeof(new.poll) <> 'object' or jsonb_typeof(new.poll -> 'q') <> 'string' or jsonb_typeof(new.poll -> 'o') <> 'array'
     or length(btrim(new.poll ->> 'q')) not between 1 and 200
     or exists (select 1 from jsonb_object_keys(new.poll) k where k not in ('q','o','m','x'))
     or (new.poll ? 'm' and not public.att_int(new.poll -> 'm', 0, 1))
     or (new.poll ? 'x' and not public.att_int(new.poll -> 'x', 1, 1))
     or (tg_op = 'INSERT' and new.poll ? 'x') then
    raise exception 'Neplatná anketa.';
  end if;
  o := new.poll -> 'o'; n := jsonb_array_length(o);
  if n not between 2 and 10
     or exists (select 1 from jsonb_array_elements(o) e where jsonb_typeof(e) <> 'string' or length(btrim(e #>> '{}')) not between 1 and 100)
     or (select count(distinct lower(btrim(e #>> '{}'))) from jsonb_array_elements(o) e) <> n then
    raise exception 'Anketa potřebuje 2 až 10 různých možností (každá nejvýš 100 znaků).';
  end if;
  if tg_op = 'UPDATE' and (new.poll - 'x') is distinct from (old.poll - 'x') then raise exception 'Anketu nejde změnit.'; end if;
  return new;
end $$;
drop trigger if exists chat_poll_check on public.chat_messages;
create trigger chat_poll_check before insert or update of poll on public.chat_messages
  for each row execute function public.chat_poll_check();

create table if not exists public.chat_poll_votes (
  message_id bigint not null references public.chat_messages(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  opt        smallint not null check (opt between 0 and 9),                                  -- pořadí možnosti od 0
  team       text not null default '',
  user_name  text not null default '',
  created_at timestamptz not null default now(),
  primary key (message_id, user_id, opt)
);
create index if not exists chat_poll_votes_team_idx on public.chat_poll_votes(team, message_id);
create index if not exists chat_poll_votes_user_idx on public.chat_poll_votes(user_id);
alter table public.chat_poll_votes enable row level security;
drop policy if exists cpoll_select on public.chat_poll_votes;
create policy cpoll_select on public.chat_poll_votes for select to authenticated using (public.can_chat(team));
-- zápis jen přes funkci chat_poll_vote (žádné pravidlo pro insert/update/delete)

-- Hlas v anketě: opts = vybrané možnosti (prázdné pole = zrušit hlas). Předchozí hlas uživatele se nahradí.
create or replace function public.chat_poll_vote(mid bigint, opts int[]) returns void
language plpgsql security definer set search_path = public as
$$ declare m public.chat_messages; o int[]; nm text; begin
  select * into m from public.chat_messages where id = mid;
  if not found or m.poll is null or not public.can_chat(m.team) then raise exception 'Anketa nenalezena.'; end if;
  if coalesce(m.poll ->> 'x', '') = '1' then raise exception 'Anketa je už ukončená.'; end if;
  select coalesce(array_agg(distinct x order by x), '{}') into o from unnest(coalesce(opts, '{}')) x;
  if exists (select 1 from unnest(o) x where x < 0 or x >= jsonb_array_length(m.poll -> 'o')) then raise exception 'Neplatná možnost ankety.'; end if;
  if cardinality(o) > 1 and coalesce(m.poll ->> 'm', '0') <> '1' then raise exception 'V této anketě jde vybrat jen jedna možnost.'; end if;
  select p.name into nm from public.profiles p where p.id = auth.uid();
  delete from public.chat_poll_votes v where v.message_id = mid and v.user_id = auth.uid();
  insert into public.chat_poll_votes (message_id, user_id, opt, team, user_name)
    select mid, auth.uid(), x, m.team, coalesce(nm, '') from unnest(o) x;
end $$;

-- Ukončení ankety (už nejde hlasovat, výsledky zůstanou): autor, trenér kategorie, správce
create or replace function public.chat_poll_close(mid bigint) returns void
language plpgsql security definer set search_path = public as
$$ declare m public.chat_messages; begin
  select * into m from public.chat_messages where id = mid;
  if not found or m.poll is null or not public.can_chat(m.team) then raise exception 'Anketa nenalezena.'; end if;
  if not (m.sender_id = auth.uid() or public.is_admin()
          or (public.app_role() = 'c' and m.team in (public.app_team(), 'T-' || public.app_team()))) then
    raise exception 'Anketu může ukončit jen její autor nebo trenér kategorie.';
  end if;
  update public.chat_messages set poll = poll || '{"x": 1}'::jsonb where id = mid;
end $$;

-- ---------------------------------------------------------------------
-- Upozornění pro šéftrenéra mládeže (vybrané kategorie a druhy, viz head_wants)
-- Nové akce, zrušení/změny a výsledky hlásí databáze sama (nezáleží na tom, zda trenér upozornil rodiče).
-- ---------------------------------------------------------------------
create or replace function public.notifications_kind() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  if new.kind is null then
    new.kind := case when new.text like '🩹%' then 'exc' when new.text like '⚠ Trenér%' then 'coach' end;   -- omluvy a nepřítomnost trenéra posílá aplikace
  end if;
  return new;
end $$;
drop trigger if exists notifications_kind on public.notifications;
create trigger notifications_kind before insert on public.notifications
  for each row execute function public.notifications_kind();

create or replace function public.head_notify(t text, k text, txt text, tb text) returns void
language plpgsql security definer set search_path = public as
$$ begin
  if exists (select 1 from public.profiles p where p.role = 's' and public.head_wants(p.id, t, k)) then   -- bez zájemců nic nevzniká
    insert into public.notifications (aud, team, text, tab, kind) values ('H', t, txt, tb, k);
  end if;
end $$;

create or replace function public.events_head_notify() returns trigger
language plpgsql security definer set search_path = public as
$$ declare what text; tb text; d text; begin
  what := case when new.kind = 't' then 'Trénink' when new.tour then 'Turnaj ' || new.opponent else 'Zápas vs. ' || new.opponent end;
  tb := case when new.kind = 't' then 'att' else 'ev' end;
  d := to_char(new.event_date, 'FMDD.FMMM.') || coalesce(' v ' || nullif(new.time, ''), '');
  if tg_op = 'INSERT' then
    if new.plan_id is null and not new.cancelled then                  -- tréninky z rozvrhu hřišť se nehlásí
      perform public.head_notify(new.team, 'new', '📅 Nový ' || lower(left(what, 1)) || substr(what, 2) || ' ' || d || ' (' || new.team || ')', tb);
    end if;
  elsif new.cancelled is distinct from old.cancelled then
    perform public.head_notify(new.team, 'chg', case when new.cancelled then '❌ ' || what || ' ' || d || ' (' || new.team || ') je zrušen'
                                                     else '↩ ' || what || ' ' || d || ' (' || new.team || ') zase platí' end, tb);
  elsif not new.cancelled and (new.event_date is distinct from old.event_date or new.time is distinct from old.time) then
    perform public.head_notify(new.team, 'chg', '🕒 Změna: ' || what || ' je nově ' || d || ' (' || new.team || ')', tb);
  elsif new.finished and not old.finished and new.tour then
    perform public.head_notify(new.team, 'res', '🏅 ' || what || ' (' || new.team || ') je odehraný', 'ev');
  end if;
  return null;
end $$;
drop trigger if exists events_head_notify on public.events;
create trigger events_head_notify after insert or update on public.events
  for each row execute function public.events_head_notify();

create or replace function public.results_head_notify() returns trigger
language plpgsql security definer set search_path = public as
$$ begin
  perform public.head_notify(new.team, 'res', '🏁 Výsledek ' || new.team || ': ' || case when new.home
      then 'Unie Hlubina ' || new.score_us || ':' || new.score_them || ' ' || new.opponent
      else new.opponent || ' ' || new.score_them || ':' || new.score_us || ' Unie Hlubina' end, 'ev');
  return null;
end $$;
drop trigger if exists results_head_notify on public.results;
create trigger results_head_notify after insert on public.results
  for each row execute function public.results_head_notify();


-- ---------------------------------------------------------------------
-- ZDRAVOTNÍ PROHLÁŠENÍ RODIČE (čestné prohlášení o zdravotní způsobilosti dítěte, podepsané online)
--  * health_decl_text – znění prohlášení po verzích (nová verze = nový řádek; podepsané prohlášení si drží svou verzi)
--  * health_declarations – podpisy: kdo, za koho, kdy, verze textu, podpis (obrázek), IP a prohlížeč, platnost 1 rok
--  Zápis jen přes funkce sign_health_declaration / revoke_health_declaration. Vidí rodiče dítěte, trenéři kategorie, vedení, šéftrenér.
--  Ukládá se jen prohlášení a volitelně alergie a léky – žádné diagnózy.
-- ---------------------------------------------------------------------
create table if not exists public.health_decl_text (
  version    text primary key,
  title      text not null,
  body       text not null,                       -- odstavce oddělené prázdným řádkem
  created_at timestamptz not null default now()
);
alter table public.health_decl_text enable row level security;
drop policy if exists hdt_select on public.health_decl_text;
create policy hdt_select on public.health_decl_text for select to authenticated using (true);
drop policy if exists hdt_write on public.health_decl_text;
create policy hdt_write on public.health_decl_text for insert to authenticated with check ((select public.is_mgmt()));

insert into public.health_decl_text (version, title, body) values ('2026-12',
'Čestné prohlášení zákonného zástupce o zdravotní způsobilosti dítěte',
$txt$1. Prohlašuji, že jsem zákonným zástupcem uvedeného dítěte (nebo osobou oprávněnou za něj v této věci jednat).

2. Prohlašuji, že podle mých nejlepších znalostí je dítě zdravotně způsobilé k účasti na trénincích, zápasech a turnajích klubu TJ Unie Hlubina a k fyzické zátěži, která je s nimi obvykle spojena, a že mu lékař sportovní činnost nezakázal ani neomezil.

3. Prohlašuji, že jsem klubu sdělil(a) všechny skutečnosti o zdravotním stavu dítěte, které mohou být pro sportovní činnost podstatné – zejména alergie, astma, srdeční nebo oběhové potíže, epilepsii, cukrovku a pravidelně užívané léky. Uvádím je v polích „Alergie“ a „Pravidelně užívané léky“ níže, případně jsem je sdělil(a) přímo trenérovi.

4. Zavazuji se bez zbytečného odkladu oznámit trenérovi kategorie (v aplikaci nebo osobně) každou změnu zdravotního stavu dítěte, která může mít vliv na sportovní činnost, zejména nemoc, úraz, nově zjištěnou zdravotní potíž nebo zákaz či omezení sportu lékařem. Nemocné dítě (např. s horečkou) na trénink ani zápas neposílám.

5. Beru na vědomí, že fotbal je kontaktní sport a že i při dodržení pravidel a řádném dohledu může dojít ke zranění. Trenéři nemají zdravotnické vzdělání, zdravotní stav dítěte posoudit nemohou a při vedení tréninků a zápasů vycházejí z údajů uvedených v tomto prohlášení.

6. Beru na vědomí, že pokud zdravotní potíž dítěte zamlčím nebo uvedu nepravdivé či neúplné údaje, jde újma, která v důsledku toho vznikne, k mé tíži a odpovědnost klubu a trenérů se v tomto rozsahu snižuje nebo zaniká (§ 2918 občanského zákoníku). Toto prohlášení nevylučuje odpovědnost klubu za újmu, kterou by sám způsobil porušením svých povinností.

7. Souhlasím, aby trenér nebo jiná osoba pověřená klubem v případě potřeby poskytla dítěti první pomoc, přivolala zdravotnickou záchrannou službu (155 / 112) a předala záchranářům údaje uvedené v tomto prohlášení. Klub mě o každé takové události bez odkladu informuje.

8. Výslovně souhlasím se zpracováním údajů o zdravotním stavu dítěte uvedených v tomto prohlášení (alergie, pravidelně užívané léky) klubem TJ Unie Hlubina jako správcem osobních údajů, a to za účelem zajištění bezpečnosti dítěte při sportovní činnosti (čl. 9 odst. 2 písm. a) nařízení GDPR). Údaje vidí jen trenéři kategorie dítěte a vedení klubu a nepředávají se dalším osobám, s výjimkou zdravotníků v případě nouze. Prohlášení se uchovává po dobu členství dítěte v klubu a poté nejdéle 3 roky kvůli případnému uplatnění nebo obhajobě právních nároků. Souhlas mohu kdykoli odvolat v aplikaci nebo u vedení klubu; odvolání se nedotýká zpracování, které proběhlo před ním.

9. Prohlášení platí 12 měsíců ode dne podpisu; poté ho podepíšu znovu. Podepisuji ho elektronicky v aplikaci klubu po přihlášení do svého účtu: zaškrtnutím souhlasu, vyplněním svého celého jména a podpisem prstem nebo myší. Spolu s prohlášením se uloží datum a čas podpisu, můj účet, verze tohoto textu, IP adresa a údaje o zařízení.$txt$)
on conflict (version) do nothing;

create table if not exists public.health_declarations (
  id          bigint generated always as identity primary key,
  player_id   uuid not null references public.players(id) on delete cascade,
  parent_id   uuid references public.profiles(id) on delete set null,   -- účet, ze kterého se podepsalo
  signer_name text not null,                                            -- celé jméno napsané rodičem
  version     text not null references public.health_decl_text(version),
  allergies   text not null default '',
  medication  text not null default '',
  signature   text not null,                                            -- podpis prstem/myší (PNG jako data URL)
  signed_at   timestamptz not null default now(),
  valid_until date not null,
  ip          text not null default '',
  user_agent  text not null default '',
  revoked_at  timestamptz                                               -- rodič odvolal souhlas → prohlášení neplatí
);
create index if not exists health_decl_player_idx on public.health_declarations(player_id, signed_at desc);
create index if not exists health_decl_parent_idx on public.health_declarations(parent_id);
alter table public.health_declarations enable row level security;
drop policy if exists hdecl_select on public.health_declarations;
create policy hdecl_select on public.health_declarations for select to authenticated using (public.can_see_player(player_id));
-- zápis jen přes funkce níže (žádné pravidlo pro insert/update/delete)

-- Rodič podepíše prohlášení za své dítě. Alergie se zapíšou i k hráči, léky se připíšou ke zdravotním omezením.
create or replace function public.sign_health_declaration(pid uuid, p_version text, p_name text, p_allergies text, p_medication text, p_signature text)
returns bigint
language plpgsql security definer set search_path = public as
$$ declare h json; nm text := left(btrim(coalesce(p_name, '')), 120); al text := left(btrim(coalesce(p_allergies, '')), 500);
           md text := left(btrim(coalesce(p_medication, '')), 500); pl public.players; nid bigint; ipx text := ''; ua text := ''; begin
  if not exists (select 1 from public.parent_players where parent_id = auth.uid() and player_id = pid) then
    raise exception 'Prohlášení smí podepsat jen rodič dítěte.';
  end if;
  if not exists (select 1 from public.health_decl_text where version = p_version) then raise exception 'Neznámá verze prohlášení.'; end if;
  if char_length(nm) < 5 or nm !~ '\S+\s+\S+' then raise exception 'Napište své celé jméno (jméno a příjmení).'; end if;
  if p_signature is null or char_length(p_signature) > 400000 or p_signature !~ '^data:image/png;base64,[A-Za-z0-9+/=]+$' then
    raise exception 'Chybí podpis.';
  end if;
  begin                                                                  -- IP a prohlížeč z hlaviček požadavku (Supabase API), když jsou k dispozici
    h := nullif(current_setting('request.headers', true), '')::json;
    ipx := left(btrim(split_part(coalesce(h ->> 'x-forwarded-for', h ->> 'x-real-ip', ''), ',', 1)), 60);
    ua := left(coalesce(h ->> 'user-agent', ''), 300);
  exception when others then ipx := ''; ua := '';
  end;
  insert into public.health_declarations (player_id, parent_id, signer_name, version, allergies, medication, signature, valid_until, ip, user_agent)
  values (pid, auth.uid(), nm, p_version, al, md, p_signature, (current_date + interval '1 year')::date, ipx, ua)
  returning id into nid;
  update public.players set allergies = al,
         limitations = case when md = '' or position(lower(md) in lower(limitations)) > 0 then limitations
                            else left(btrim(limitations || case when btrim(limitations) = '' then '' else '; ' end || 'Léky: ' || md), 500) end
   where id = pid returning * into pl;
  insert into public.notifications (aud, team, kid, text, tab, by_user)
  values ('C', pl.team, pl.short_name, '🩺 Rodič podepsal zdravotní prohlášení: ' || pl.full_name, 'ros', auth.uid());
  return nid;
end $$;

-- Rodič odvolá souhlas (prohlášení přestane platit; záznam zůstane jako doklad, že platilo do odvolání)
create or replace function public.revoke_health_declaration(p_id bigint) returns void
language plpgsql security definer set search_path = public as
$$ declare d public.health_declarations; pl public.players; begin
  select * into d from public.health_declarations where id = p_id;
  if not found or not exists (select 1 from public.parent_players where parent_id = auth.uid() and player_id = d.player_id) then
    raise exception 'Prohlášení smí odvolat jen rodič dítěte.';
  end if;
  if d.revoked_at is not null then return; end if;
  update public.health_declarations set revoked_at = now() where id = p_id;
  select * into pl from public.players where id = d.player_id;
  insert into public.notifications (aud, team, kid, text, tab, by_user)
  values ('C', pl.team, pl.short_name, '⚠ Rodič odvolal zdravotní prohlášení: ' || pl.full_name, 'ros', auth.uid());
end $$;


-- ---------------------------------------------------------------------
-- 5. OPRÁVNĚNÍ ROLÍ (RLS je filtruje; anon nemá k datům přístup)
-- ---------------------------------------------------------------------
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
revoke all on all tables in schema public from anon;
revoke all on public.app_config from authenticated;
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated;
revoke execute on function public.handle_new_user(), public.sync_user_email() from public, anon, authenticated;
-- Zpřísnění: TRUNCATE obchází RLS a REFERENCES/TRIGGER přihlášený nepotřebuje; triggerové funkce nejdou volat přes API
revoke truncate, references, trigger on all tables in schema public from authenticated, anon;
revoke all on public.events_skip from authenticated;
do $$ declare r record; begin
  for r in select p.oid::regprocedure as f from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prorettype = 'trigger'::regtype
  loop execute format('revoke execute on function %s from public, anon, authenticated', r.f); end loop;
end $$;
-- Pravidelné úlohy volá jen pg_cron; před přihlášením jdou volat jen keepalive a login_config
revoke execute on function public.coach_pre_training_summary(), public.flush_push_queue(), public.note_reminders(),
  public.purge_client_errors(), public.purge_chats() from authenticated;
revoke all on public.push_queue from authenticated;
revoke execute on function public.head_notify(text, text, text, text) from public, anon, authenticated;   -- upozornění šéftrenérům vkládá jen databáze
grant execute on function public.keepalive(), public.login_config() to anon;
alter default privileges in schema public revoke execute on functions from public, anon;
alter default privileges in schema public revoke truncate, references, trigger on tables from anon, authenticated;


-- ---------------------------------------------------------------------
-- 6. REALTIME – okamžité překreslení u všech přihlášených
-- ---------------------------------------------------------------------
do $$ declare t text; begin
  foreach t in array array['chat_messages','attendance','notifications','events','club_messages','plan',
                           'nominations','player_payments','players','parent_players','profiles','results','teams','settings','direct_messages','coach_attendance','player_absence','absence_periods',
                           'event_comments','venues','event_plans','notes','chat_reactions','chat_poll_votes','health_declarations']
  loop
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;


-- ---------------------------------------------------------------------
-- FAČR ID hráče (registrační číslo z is.fotbal.cz). Prázdné = hráč není registrován.
-- Upravuje trenér kategorie a vedení (stejná pravidla jako ostatní údaje hráče).
-- ---------------------------------------------------------------------
alter table public.players add column if not exists facr_id text not null default '';
alter table public.players drop constraint if exists players_facr_id_check;
alter table public.players add constraint players_facr_id_check check (facr_id ~ '^[0-9]{0,10}$');


-- ---------------------------------------------------------------------
-- 7. PRVNÍ SPRÁVCE (spusťte JEDNOU ručně, po vytvoření uživatele)
--    Authentication → Users → Add user (e-mail + heslo, zaškrtněte Auto Confirm),
--    potom nahraďte e-mail a spusťte:
--
--    update public.profiles set role = 'v', name = 'Jan Novák' where email = 'spravce@vas-klub.cz';
--
--    Další účty už zakládá tento správce v aplikaci (záložka Uživatelé).
-- ---------------------------------------------------------------------

-- Aby API hned vidělo nové sloupce a funkce (jinak hlásí „Could not find the column … in the schema cache“)
notify pgrst, 'reload schema';
