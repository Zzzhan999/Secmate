-- ============================================================
-- 2026-12-31 · 兑换码（Redeem Code）
-- 场景：个人开发者暂时没有支付资质时，用"卖码 + 自助兑换"开通 Pro。
-- 幂等：可重复执行，不会破坏已有数据。
-- 执行：Supabase SQL Editor 中整段执行一次。
-- ============================================================

-- ========== 1. 兑换码表 ==========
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

-- ========== 2. 行级安全：不建任何 policy ==========
-- 故意不给 select/insert 权限：兑换码只能由服务端（service_role）经 RPC 核销，
-- 前端永远查不到"这个码是否存在"，从而避免枚举爆破。
alter table public.redeem_codes enable row level security;

-- ========== 3. 核销 RPC：单事务内完成「锁码 → 标记已用 → 续期订阅 → 升级 profile」 ==========
-- 返回 jsonb：{"ok": true, "plan": "pro", "days": 90, "expires_at": "..."}
--             {"ok": false, "reason": "not_found" | "used" | "revoked" | "no_user"}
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
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'reason', 'no_user');
  end if;

  if not exists (select 1 from public.profiles where id = p_user_id) then
    return jsonb_build_object('ok', false, 'reason', 'no_user');
  end if;

  -- 行锁：同一个码被并发兑换时，第二个请求会等在锁上，拿到 used 状态后拒绝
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

  -- 续期而不是重置：已买过季卡的用户再兑一张，天数在原到期时间上叠加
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
    set plan = 'pro',
        status = 'active',
        expires_at = v_expires,
        provider = 'redeem';

  update public.profiles set plan = 'pro' where id = p_user_id;

  return jsonb_build_object(
    'ok', true,
    'plan', 'pro',
    'days', v_row.days,
    'expires_at', v_expires,
    'code_id', v_row.id
  );
end;
$$;

grant execute on function public.redeem_code(text, uuid) to service_role;

-- ========== 4. 生成码 / 管理码（只在 SQL Editor 里手动跑，别给前端） ==========
-- 批量生成 20 张 90 天季卡（SM-XXXX-XXXX 格式，易读易抄）：
-- insert into public.redeem_codes (code, days, note)
-- select 'SM-' || upper(substr(md5(random()::text || clock_timestamp()::text), 1, 4))
--        || '-' || upper(substr(md5(random()::text || clock_timestamp()::text), 5, 4)),
--        90, '季卡 2026-12'
-- from generate_series(1, 20);
--
-- 查还没卖出去的码：
-- select code, days, created_at from public.redeem_codes where status = 'unused' order by created_at desc;
--
-- 作废某个码（例如买家退款）：
-- update public.redeem_codes set status = 'revoked' where code = 'SM-XXXX-XXXX';
--
-- 看某个用户已经兑换过几张：
-- select code, days, used_at from public.redeem_codes where used_by = '用户 uuid' order by used_at desc;
