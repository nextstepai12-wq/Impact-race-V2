-- سباق الأثر | NextStep AI — شغّله في Supabase > SQL Editor (قابل لإعادة التشغيل)
-- كل العناصر هنا بالبادئة ir_ (جداول، عروض، دوال، سياسات، bucket) ولا تلمس أي جدول قديم لديك.
create table if not exists ir_settings(
  id int primary key default 1 check (id=1),
  title text default 'سباق الأثر',
  start_at timestamptz, end_at timestamptz,
  whatsapp_url text, linkedin_url text);
insert into ir_settings(id) values (1) on conflict do nothing;
update ir_settings set linkedin_url='https://www.linkedin.com/in/nextstep-ai/' where id=1 and linkedin_url is null;
update ir_settings set whatsapp_url='https://chat.whatsapp.com/FUKJyg2x6ToGWJq1hQ6iTa' where id=1 and whatsapp_url is null;

create sequence if not exists ir_code_seq;
create table if not exists ir_profiles(
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null, email text, avatar_url text, linkedin_url text,
  code text unique not null default ('IMPACT-'||lpad(nextval('ir_code_seq')::text,4,'0')),
  role text not null default 'participant' check (role in ('participant','admin')),
  suspended boolean not null default false,
  created_at timestamptz default now());
alter table ir_profiles add column if not exists terms_accepted_at timestamptz;

create table if not exists ir_referrals(
  id uuid primary key default gen_random_uuid(),
  participant_id uuid not null references ir_profiles(id) on delete cascade,
  person_name text not null, person_key text not null,
  type text not null check (type in ('linkedin_follow','whatsapp_join')),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  notes text, created_at timestamptz default now(), verified_at timestamptz);
-- منع احتساب الشخص نفسه مرتين لنفس نوع الإنجاز
create unique index if not exists ir_ref_unique on ir_referrals(type, person_key) where status <> 'rejected';

-- لا نستخدم Trigger على auth.users (المشروع مشترك مع مواقع أخرى). الانضمام يتم صراحةً عبر ir_join بعد الموافقة على الشروط.
drop trigger if exists ir_on_signup on auth.users;
drop function if exists ir_new_user();
create or replace function ir_join(p_name text, p_linkedin text) returns void language plpgsql security definer set search_path=public as $$
begin
  if auth.uid() is null then raise exception 'login required'; end if;
  insert into ir_profiles(id,full_name,email,linkedin_url,terms_accepted_at)
  select u.id, coalesce(nullif(trim(p_name),''),'مشارك'), u.email, nullif(trim(p_linkedin),''), now() from auth.users u where u.id=auth.uid()
  on conflict (id) do nothing;
end $$;

create or replace function ir_is_admin() returns boolean language sql security definer stable set search_path=public as
$$ select exists(select 1 from ir_profiles where id=auth.uid() and role='admin') $$;

alter table ir_settings enable row level security;
alter table ir_profiles enable row level security;
alter table ir_referrals enable row level security;

revoke all on ir_settings, ir_profiles, ir_referrals from anon, authenticated;
grant select on ir_settings to anon, authenticated;
grant update on ir_settings to authenticated;
grant select on ir_profiles, ir_referrals to authenticated;
grant update(full_name, avatar_url, linkedin_url) on ir_profiles to authenticated;

drop policy if exists ir_s_read on ir_settings;   create policy ir_s_read on ir_settings for select using (true);
drop policy if exists ir_s_upd on ir_settings;    create policy ir_s_upd on ir_settings for update using (ir_is_admin()) with check (ir_is_admin());
drop policy if exists ir_p_read on ir_profiles;   create policy ir_p_read on ir_profiles for select using (id=auth.uid() or ir_is_admin());
drop policy if exists ir_p_upd on ir_profiles;    create policy ir_p_upd on ir_profiles for update using (id=auth.uid()) with check (id=auth.uid());
drop policy if exists ir_r_read on ir_referrals;  create policy ir_r_read on ir_referrals for select using (participant_id=auth.uid() or ir_is_admin());

-- عروض عامة (بدون بريد أو هاتف أو بيانات المستقطَبين)
create or replace view ir_leaderboard as
select p.id, p.full_name, p.avatar_url, p.code,
  count(r.id) filter (where r.type='linkedin_follow' and r.status='approved')::int as li,
  count(r.id) filter (where r.type='whatsapp_join' and r.status='approved')::int as wa,
  count(r.id) filter (where r.status='approved')::int as total
from ir_profiles p left join ir_referrals r on r.participant_id=p.id
where p.role='participant' and not p.suspended
group by p.id order by total desc, p.created_at asc;

create or replace view ir_stats as
select (select count(*) from ir_profiles where role='participant')::int as participants,
  (select count(*) from ir_referrals where status='approved' and type='linkedin_follow')::int as li,
  (select count(*) from ir_referrals where status='approved' and type='whatsapp_join')::int as wa;
grant select on ir_leaderboard, ir_stats to anon, authenticated;

-- عمليات الإدارة (تتحقق من الصلاحية على الخادم)
create or replace function ir_add_referral(p_participant uuid, p_name text, p_type text, p_key text, p_status text, p_notes text default null)
returns void language plpgsql security definer set search_path=public as $$
begin
  if not ir_is_admin() then raise exception 'not allowed'; end if;
  insert into ir_referrals(participant_id,person_name,person_key,type,status,notes,verified_at)
  values(p_participant, trim(p_name), lower(trim(p_key)), p_type, p_status, p_notes, case when p_status='approved' then now() end);
end $$;
create or replace function ir_set_status(p_id uuid, p_status text) returns void language plpgsql security definer set search_path=public as $$
begin
  if not ir_is_admin() then raise exception 'not allowed'; end if;
  update ir_referrals set status=p_status, verified_at=case when p_status='approved' then now() else null end where id=p_id;
end $$;
create or replace function ir_delete_referral(p_id uuid) returns void language plpgsql security definer set search_path=public as $$
begin
  if not ir_is_admin() then raise exception 'not allowed'; end if;
  delete from ir_referrals where id=p_id;
end $$;
create or replace function ir_set_suspended(p_id uuid, p_val boolean) returns void language plpgsql security definer set search_path=public as $$
begin
  if not ir_is_admin() then raise exception 'not allowed'; end if;
  update ir_profiles set suspended=p_val where id=p_id and role='participant';
end $$;
revoke all on function ir_add_referral, ir_set_status, ir_delete_referral, ir_set_suspended, ir_join from public, anon;
grant execute on function ir_add_referral, ir_set_status, ir_delete_referral, ir_set_suspended, ir_join, ir_is_admin to authenticated;

-- تخزين الصور الشخصية
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('ir-avatars','ir-avatars',true,2097152,array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;
drop policy if exists ir_av_read on storage.objects;  create policy ir_av_read on storage.objects for select using (bucket_id='ir-avatars');
drop policy if exists ir_av_ins on storage.objects;   create policy ir_av_ins on storage.objects for insert to authenticated with check (bucket_id='ir-avatars' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists ir_av_upd on storage.objects;   create policy ir_av_upd on storage.objects for update to authenticated using (bucket_id='ir-avatars' and (storage.foldername(name))[1]=auth.uid()::text);

-- بعد أن تسجّل حسابك في الموقع، اجعله مديرًا (غيّر البريد):
-- update ir_profiles set role='admin' where email='YOUR_EMAIL@example.com';
