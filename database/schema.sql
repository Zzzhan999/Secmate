-- ============================================================
-- SecMate 数据库 Schema（在 Supabase SQL Editor 中执行）
-- 说明：auth.users 由 Supabase Auth 自动创建，本文件只创建业务表并与其关联。
-- 执行顺序：schema.sql → seed_prompts.sql
-- ============================================================

create extension if not exists "pgcrypto";

-- ========== 1. 用户档案：与 auth.users 1:1 ==========
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique,
  plan text not null default 'free' check (plan in ('free', 'pro')),
  created_at timestamptz not null default now()
);

-- 新用户注册时自动创建档案（Supabase 官方推荐模式）
-- 用户名撞车时加数字后缀（如 admin、admin2），保证 profile 行始终创建成功
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  base_name text := coalesce(new.raw_user_meta_data->>'username', split_part(new.email, '@', 1));
  uname text := base_name;
  suffix int := 1;
begin
  while exists (select 1 from public.profiles where username = uname) loop
    suffix := suffix + 1;
    uname := base_name || suffix::text;
  end loop;
  insert into public.profiles (id, username)
  values (new.id, uname)
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ========== 2. 分析记录 ==========
create table if not exists public.analyses (
  id bigserial primary key,
  user_id uuid references public.profiles(id) on delete cascade, -- 可空：匿名分析
  input_type text not null default 'general'
    check (input_type in ('http', 'error', 'code', 'ctf', 'linux', 'protocol', 'general')),
  input_text text not null,
  result_md text,
  model text,
  tokens_in int not null default 0,
  tokens_out int not null default 0,
  created_at timestamptz not null default now()
);
create index if not exists idx_analyses_user_created
  on public.analyses (user_id, created_at desc);

-- ========== 3. 每日配额计数（联合主键保证一人一天一行） ==========
create table if not exists public.daily_usage (
  user_id uuid references public.profiles(id) on delete cascade,
  usage_date date not null default current_date,
  count int not null default 0,
  primary key (user_id, usage_date)
);

-- ========== 4. 订阅 ==========
create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  plan text not null check (plan in ('free', 'pro')),
  status text not null default 'active' check (status in ('active', 'canceled', 'expired')),
  started_at timestamptz not null default now(),
  expires_at timestamptz,
  provider text,
  provider_customer_id text
);

-- ========== 5. 订单（支付接口预留，阶段4 接入） ==========
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  amount_cents int not null,
  currency text not null default 'CNY',
  plan text not null check (plan in ('free', 'pro')),
  status text not null default 'pending' check (status in ('pending', 'paid', 'failed', 'refunded')),
  provider text,
  created_at timestamptz not null default now()
);

-- ========== 6. Prompt 模板（阶段5 后台管理） ==========
create table if not exists public.prompts (
  id serial primary key,
  scene text not null check (scene in ('http', 'error', 'code', 'ctf', 'linux', 'protocol', 'general')),
  name text not null,
  system_prompt text not null,
  version int not null default 1,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

-- ========== 7. 分享链接（阶段5） ==========
create table if not exists public.shared_links (
  id uuid primary key default gen_random_uuid(),
  analysis_id bigint not null unique references public.analyses(id) on delete cascade,
  slug text not null unique,
  is_public boolean not null default true,
  expires_at timestamptz,
  created_at timestamptz not null default now()
);

-- ========== 8. 行级安全：默认拒绝，阶段4 按需放行（服务端走 service_role 不受限） ==========
alter table public.profiles enable row level security;
alter table public.analyses enable row level security;
alter table public.daily_usage enable row level security;
alter table public.subscriptions enable row level security;
alter table public.orders enable row level security;
alter table public.prompts enable row level security;
alter table public.shared_links enable row level security;

-- ========== 9. 配额原子扣减 RPC（阶段4）：未超限则 +1 并返回新计数；超限返回空结果 ==========
create or replace function public.check_and_increment_usage(p_user_id uuid, p_limit int)
returns int
language sql
security definer set search_path = public
as $$
  insert into public.daily_usage (user_id, usage_date, count)
  values (p_user_id, current_date, 1)
  on conflict (user_id, usage_date)
  do update set count = public.daily_usage.count + 1
  where public.daily_usage.count < p_limit
  returning count;
$$;
grant execute on function public.check_and_increment_usage(uuid, int) to service_role;

-- ========== 10. 兑换码（阶段4，2026-12-31）：无支付资质时的开通通道 ==========
-- 已有库请改跑 database/migrations/2026-12-31_redeem_codes.sql（幂等）
create table if not exists public.redeem_codes (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  plan text not null default 'pro' check (plan in ('pro')),
  days int not null check (days > 0 and days <= 3660),
  status text not null default 'unused' check (status in ('unused', 'used', 'revoked')),
  used_by uuid references public.profiles(id) on delete set null,
  used_at timestamptz,
  note text,
  created_at timestamptz not null default now()
);
create index if not exists idx_redeem_codes_status
  on public.redeem_codes (status, created_at desc);

-- 不建 policy：兑换码只允许服务端经 RPC 核销，前端查不到码是否存在
alter table public.redeem_codes enable row level security;

create or replace function public.redeem_code(p_code text, p_user_id uuid)
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_row public.redeem_codes%rowtype;
  v_base timestamptz;
  v_expires timestamptz;
begin
  if p_user_id is null or not exists (select 1 from public.profiles where id = p_user_id) then
    return jsonb_build_object('ok', false, 'reason', 'no_user');
  end if;

  select * into v_row
  from public.redeem_codes
  where code = upper(btrim(p_code))
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if v_row.status <> 'unused' then
    return jsonb_build_object('ok', false, 'reason', v_row.status);
  end if;

  update public.redeem_codes
     set status = 'used', used_by = p_user_id, used_at = now()
   where id = v_row.id;

  select max(expires_at) into v_base
  from public.subscriptions
  where user_id = p_user_id and status = 'active';

  if v_base is null or v_base < now() then
    v_base := now();
  end if;
  v_expires := v_base + make_interval(days => v_row.days);

  insert into public.subscriptions (user_id, plan, status, started_at, expires_at, provider)
  values (p_user_id, 'pro', 'active', now(), v_expires, 'redeem')
  on conflict (user_id) do update
    set plan = 'pro', status = 'active', expires_at = v_expires, provider = 'redeem';

  update public.profiles set plan = 'pro' where id = p_user_id;

  return jsonb_build_object('ok', true, 'plan', 'pro', 'days', v_row.days,
                            'expires_at', v_expires, 'code_id', v_row.id);
end;
$$;

grant execute on function public.redeem_code(text, uuid) to service_role;
