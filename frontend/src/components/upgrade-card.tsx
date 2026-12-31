import Link from "next/link";
import { Crown } from "lucide-react";

import { buttonVariants } from "@/components/ui/button";

export function UpgradeCard() {
  return (
    <div className="rounded-xl border border-emerald-500/40 bg-emerald-500/5 p-6 text-center">
      <Crown className="mx-auto size-8 text-emerald-500" />
      <h3 className="mt-3 text-lg font-semibold">今日免费额度已用完</h3>
      <p className="mt-1 text-sm text-muted-foreground">
        Free 方案每日 5 次分析，明天 0 点自动恢复。已有 Pro 兑换码可以立即开通，
        Pro 每日 50 次并保留完整分析历史。
      </p>
      <Link href="/pricing#redeem" className={buttonVariants({ className: "mt-4" })}>
        用兑换码开通 Pro
      </Link>
    </div>
  );
}
