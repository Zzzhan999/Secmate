import { NextRequest } from "next/server";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

const BACKEND_API_URL = process.env.BACKEND_API_URL || "http://localhost:8000";

function jsonResponse(payload: unknown, status: number) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}

// POST-only 代理：兑换码核销。必须带 Authorization，匿名不允许兑换。
export async function POST(request: NextRequest) {
  const auth = request.headers.get("authorization");
  if (!auth) {
    return jsonResponse(
      { detail: { code: "unauthorized", message: "请先登录后再兑换。" } },
      401,
    );
  }

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return jsonResponse(
      { detail: { code: "bad_request", message: "请求格式错误。" } },
      400,
    );
  }

  const upstream = await fetch(`${BACKEND_API_URL}/api/v1/redeem`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: auth,
      "X-Forwarded-For":
        request.headers.get("x-forwarded-for") ||
        request.headers.get("x-real-ip") ||
        "127.0.0.1",
    },
    body: JSON.stringify(body),
    signal: request.signal,
  });

  const text = await upstream.text();
  return new Response(text, {
    status: upstream.status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}
