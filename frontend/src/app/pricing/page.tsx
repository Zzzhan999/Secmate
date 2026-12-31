"use client";

import { useEffect, useState } from "react";

import { SiteHeader } from "@/components/site-header";
import { Button } from "@/components/ui/button";
import {
  fetchPlans,
  notifyQuotaRefresh,
  redeemCode,
  type PricingPlan,
} from "@/lib/api";
import { useAuth } from "@/lib/auth";

function formatExpiry(value: string | null): string {
  if (!value) return "—";
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return date.toLocaleDateString("zh-CN", { year: "numeric", month: "long", day: "numeric" });
}

export default function PricingPage() {
  const [plans, setPlans] = useState<PricingPlan[] | null>(null);
  const [error, setError] = useState<string | null>(null);

  const { session, loading } = useAuth();
  const [code, setCode] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [redeemOk, setRedeemOk] = useState<string | null>(null);
  const [redeemError, setRedeemError] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    fetchPlans()
      .then((data) => {
        if (!cancelled) setPlans(data.plans);
      })
      .catch((e: Error) => {
        if (!cancelled) setError(e.message);
      });
    return () => {
      cancelled = true;
    };
  }, []);

  async function onRedeem(e: React.FormEvent) {
    e.preventDefault();
    if (!session) {
      setRedeemError("请先登录后再兑换。");
      return;
    }
    const trimmed = code.trim();
    if (!trimmed) {
      setRedeemError("请输入兑换码。");
      return;
    }
    setSubmitting(true);
    setRedeemError(null);
    setRedeemOk(null);
    try {
      const result = await redeemCode(trimmed);
      setRedeemOk(
        `兑换成功，已开通 Pro（${result.days ?? "?"} 天），有效期至 ${formatExpiry(result.expires_at)}。`,
      );
      setCode("");
      notifyQuotaRefresh();
    } catch (e) {
      setRedeemError((e as Error).message);
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="min-h-screen bg-background text-foreground">
      <SiteHeader />
      <main className="mx-auto max-w-6xl px-4 py-12">
        <h1 className="text-center text-3xl font-bold tracking-tight">
          选择适合你的方案
        </h1>
        <p className="mx-auto mt-2 max-w-xl text-center text-sm text-muted-foreground">
          免费方案无需注册即可使用；Pro 方案用兑换码开通，兑换后立即生效
        </p>

        <section
          id="redeem"
          className="mx-auto mt-8 max-w-xl scroll-mt-24 rounded-xl border border-border bg-card/60 p-5"
        >
          <h2 className="font-semibold">已有兑换码？</h2>
          <p className="mt-1 text-sm text-muted-foreground">
            输入兑换码即可开通或续期 Pro，同一张码只能使用一次。
          </p>
          <form onSubmit={onRedeem} className="mt-4 flex flex-col gap-2 sm:flex-row">
            <input
              value={code}
              onChange={(e) => setCode(e.target.value)}
              placeholder="例如 SM-1A2B-3C4D"
              autoComplete="off"
              spellCheck={false}
              maxLength={64}
              className="h-10 flex-1 rounded-lg border border-border bg-background px-3 font-mono text-sm uppercase tracking-wider outline-none transition-colors placeholder:normal-case placeholder:tracking-normal focus:border-emerald-500/60"
            />
            <Button type="submit" disabled={submitting || loading}>
              {submitting ? "兑换中…" : "立即兑换"}
            </Button>
          </form>
          {!session && !loading && (
            <p className="mt-2 text-sm text-muted-foreground">
              兑换需要先登录账号，避免误开通到别的账号上。
            </p>
          )}
          {redeemOk && (
            <p className="mt-3 rounded-lg bg-emerald-500/10 px-3 py-2 text-sm text-emerald-700 dark:text-emerald-400">
              {redeemOk}
            </p>
          )}
          {redeemError && (
            <p className="mt-3 rounded-lg bg-destructive/10 px-3 py-2 text-sm text-destructive">
              {redeemError}
            </p>
          )}
          <p className="mt-3 text-xs text-muted-foreground">
            兑换码从哪来：作者会在闲鱼 / 微信直接发放。没有码就先免费用 Free 方案，
            每日 5 次，不用注册。
          </p>
        </section>

        {error && (
          <p className="mt-6 text-center text-sm text-destructive">{error}</p>
        )}
        {plans ? (
          <div className="mt-10 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            {plans.map((plan) => (
              <div
                key={plan.id}
                className={`flex flex-col rounded-xl border p-5 ${
                  plan.highlighted
                    ? "border-emerald-500/50 bg-emerald-500/5"
                    : "border-border bg-card/60"
                }`}
              >
                <div className="flex items-center justify-between">
                  <h2 className="font-semibold">{plan.name}</h2>
                  {plan.highlighted && (
                    <span className="rounded-full bg-emerald-500/10 px-2 py-0.5 text-xs text-emerald-600 dark:text-emerald-400">
                      推荐
                    </span>
                  )}
                </div>
                <div className="mt-3">
                  <span className="text-3xl font-bold">
                    {plan.price === 0 ? "¥0" : `¥${plan.price}`}
                  </span>
                  <span className="ml-1 text-sm text-muted-foreground">
                    {plan.price_unit}
                  </span>
                </div>
                <p className="mt-1 text-sm text-muted-foreground">
                  {plan.description}
                </p>
                <ul className="mt-4 flex-1 space-y-2 text-sm">
                  {plan.features.map((f) => (
                    <li key={f} className="flex items-start gap-2">
                      <span className="mt-1.5 size-1 shrink-0 rounded-full bg-emerald-500" />
                      {f}
                    </li>
                  ))}
                </ul>
                {plan.coming_soon ? (
                  <Button
                    variant={plan.highlighted ? "default" : "outline"}
                    className="mt-5 w-full"
                    disabled
                  >
                    {plan.cta_text}
                  </Button>
                ) : (
                  <a href="#redeem" className="mt-5 block">
                    <Button
                      variant={plan.highlighted ? "default" : "outline"}
                      className="w-full"
                    >
                      {plan.cta_text}
                    </Button>
                  </a>
                )}
              </div>
            ))}
          </div>
        ) : (
          <p className="mt-10 text-center text-sm text-muted-foreground">
            正在加载方案…
          </p>
        )}
      </main>
    </div>
  );
}
