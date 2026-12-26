import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};
const providers = new Set(["openai", "anthropic", "gemini", "deepseek", "openrouter"]);
const providerLabels: Record<string, string> = {
  openai: "OpenAI", anthropic: "Anthropic Claude", gemini: "Google Gemini",
  deepseek: "DeepSeek", openrouter: "OpenRouter",
};
const SUPABASE_PUBLISHABLE_FALLBACK = "sb_publishable_bnp36Ymv7BG-PMi6Wk0-Og_10zDP5GE";

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}
function validUuid(value: unknown): value is string {
  return typeof value === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}
function cleanString(value: unknown, max: number): string {
  return typeof value === "string" ? value.trim().slice(0, max) : "";
}
function safeError(error: unknown): string {
  const value = String(error ?? "unknown_error");
  return value.replace(/(sk-[A-Za-z0-9_-]{12,}|AIza[A-Za-z0-9_-]{20,})/g, "[redacted]").slice(0, 300);
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const publishableKey = Deno.env.get("SUPABASE_PUBLISHABLE_KEY")
    ?? Deno.env.get("SUPABASE_ANON_KEY")
    ?? SUPABASE_PUBLISHABLE_FALLBACK;
  if (!supabaseUrl || !serviceKey) return json({ error: "runtime_environment_missing" }, 503);

  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return json({ error: "authentication_required" }, 401);

  let user: { id: string; email?: string };
  try {
    const authResponse = await fetch(supabaseUrl + "/auth/v1/user", {
      headers: { apikey: publishableKey, Authorization: authorization },
      signal: AbortSignal.timeout(12000),
    });
    if (!authResponse.ok) return json({ error: "invalid_or_expired_session" }, 401);
    user = await authResponse.json();
    if (!validUuid(user?.id)) return json({ error: "invalid_user_identity" }, 401);
  } catch {
    return json({ error: "authentication_service_unavailable" }, 503);
  }

  const adminHeaders = {
    apikey: serviceKey,
    Authorization: "Bearer " + serviceKey,
    "Content-Type": "application/json",
  };
  async function rest(path: string, method = "GET", body?: unknown, prefer?: string) {
    const headers: Record<string, string> = { ...adminHeaders };
    if (prefer) headers.Prefer = prefer;
    const response = await fetch(supabaseUrl + "/rest/v1/" + path, {
      method, headers, body: body === undefined ? undefined : JSON.stringify(body),
      signal: AbortSignal.timeout(15000),
    });
    const raw = await response.text();
    if (!response.ok) throw new Error("database_request_failed:" + response.status + ":" + raw.slice(0, 180));
    return raw ? JSON.parse(raw) : null;
  }
  async function rpc(name: string, body: Record<string, unknown>) {
    const response = await fetch(supabaseUrl + "/rest/v1/rpc/" + name, {
      method: "POST", headers: adminHeaders, body: JSON.stringify(body),
      signal: AbortSignal.timeout(15000),
    });
    const raw = await response.text();
    if (!response.ok) throw new Error("secure_rpc_failed:" + response.status + ":" + raw.slice(0, 180));
    return raw ? JSON.parse(raw) : null;
  }

  try {
    const body = await req.json();
    const action = cleanString(body?.action, 40);
    const workspaceId = body?.workspace_id;
    if (!validUuid(workspaceId)) return json({ error: "valid_workspace_id_required" }, 400);

    const memberRows = await rest(
      "workspace_members?select=role&workspace_id=eq." + workspaceId
      + "&user_id=eq." + user.id + "&limit=1",
    );
    const role = memberRows?.[0]?.role;
    if (!["owner", "admin", "member"].includes(role)) return json({ error: "workspace_access_denied" }, 403);
    const isAdmin = role === "owner" || role === "admin";

    if (action === "providers_list") {
      const rows = await rest(
        "provider_connections?select=id,provider,label,status,allowed_models,last_tested_at"
        + "&workspace_id=eq." + workspaceId + "&order=provider.asc",
      );
      return json({ providers: rows ?? [] });
    }

    if (action === "provider_save") {
      if (!isAdmin) return json({ error: "workspace_admin_required" }, 403);
      const provider = cleanString(body.provider, 30);
      const apiKey = typeof body.api_key === "string" ? body.api_key.trim() : "";
      const model = cleanString(body.model, 200);
      if (!providers.has(provider)) return json({ error: "unsupported_provider" }, 400);
      if (apiKey.length < 16 || apiKey.length > 8192) return json({ error: "api_key_length_invalid" }, 400);
      if (!model || /[\u0000-\u001f]/.test(model)) return json({ error: "valid_model_required" }, 400);
      const saved = await rpc("cgn_provider_secret_upsert", {
        p_workspace_id: workspaceId, p_user_id: user.id,
        p_provider: provider, p_secret: apiKey, p_model: model,
      });
      return json({ ok: true, connection: saved });
    }

    if (action === "provider_delete") {
      if (!isAdmin) return json({ error: "workspace_admin_required" }, 403);
      const provider = cleanString(body.provider, 30);
      if (!providers.has(provider)) return json({ error: "unsupported_provider" }, 400);
      await rpc("cgn_provider_secret_delete", {
        p_workspace_id: workspaceId, p_user_id: user.id, p_provider: provider,
      });
      return json({ ok: true, provider });
    }

    async function providerConfig(provider: string, requestedModel?: string) {
      if (!providers.has(provider)) throw new Error("unsupported_provider");
      const rows = await rest(
        "provider_connections?select=provider,status,allowed_models,last_tested_at"
        + "&workspace_id=eq." + workspaceId + "&provider=eq." + provider + "&label=eq.primary&limit=1",
      );
      const connection = rows?.[0];
      if (!connection || connection.status !== "connected") throw new Error("provider_not_connected");
      const allowed = Array.isArray(connection.allowed_models) ? connection.allowed_models : [];
      const model = cleanString(requestedModel, 200) || cleanString(allowed[0], 200);
      if (!model || !allowed.includes(model)) throw new Error("model_not_allowed_for_provider_connection");
      const key = await rpc("cgn_provider_secret_read", {
        p_workspace_id: workspaceId, p_user_id: user.id, p_provider: provider,
      });
      if (typeof key !== "string" || key.length < 16) throw new Error("provider_secret_unavailable");
      return { key, model };
    }

    async function callProvider(provider: string, key: string, model: string, messages: Array<{ role: string; content: string }>) {
      let url = "";
      let headers: Record<string, string> = { "Content-Type": "application/json" };
      let payload: Record<string, unknown> = {};
      if (["openai", "deepseek", "openrouter"].includes(provider)) {
        const bases: Record<string, string> = {
          openai: "https://api.openai.com/v1",
          deepseek: "https://api.deepseek.com/v1",
          openrouter: "https://openrouter.ai/api/v1",
        };
        url = bases[provider] + "/chat/completions";
        headers.Authorization = "Bearer " + key;
        payload = { model, messages, temperature: 0.3, max_tokens: 4096 };
      } else if (provider === "anthropic") {
        url = "https://api.anthropic.com/v1/messages";
        headers["x-api-key"] = key;
        headers["anthropic-version"] = "2023-06-01";
        payload = {
          model, max_tokens: 4096, temperature: 0.3,
          system: messages.filter((m) => m.role === "system").map((m) => m.content).join("\n"),
          messages: messages.filter((m) => m.role !== "system"),
        };
      } else if (provider === "gemini") {
        url = "https://generativelanguage.googleapis.com/v1beta/models/"
          + encodeURIComponent(model) + ":generateContent?key=" + encodeURIComponent(key);
        const system = messages.filter((m) => m.role === "system").map((m) => m.content).join("\n");
        payload = {
          contents: messages.filter((m) => m.role !== "system").map((m) => ({
            role: m.role === "assistant" ? "model" : "user", parts: [{ text: m.content }],
          })),
          generationConfig: { temperature: 0.3, maxOutputTokens: 4096 },
          ...(system ? { systemInstruction: { parts: [{ text: system }] } } : {}),
        };
      }
      const response = await fetch(url, {
        method: "POST", headers, body: JSON.stringify(payload),
        signal: AbortSignal.timeout(65000),
      });
      const raw = await response.text();
      let data: any = {};
      try { data = raw ? JSON.parse(raw) : {}; } catch { data = {}; }
      if (!response.ok) {
        const providerMessage = cleanString(
          data?.error?.message ?? data?.message ?? data?.error_description ?? data?.error,
          220,
        );
        const providerCode = cleanString(data?.error?.code ?? data?.code ?? data?.error?.type, 80);
        const retryAfter = response.headers.get("retry-after");
        const detail = [providerCode, providerMessage].filter(Boolean).join(": ");
        throw new Error(
          "provider_request_failed:" + response.status
          + (detail ? ":" + detail : "")
          + (retryAfter ? ":retry_after=" + retryAfter : ""),
        );
      }
      if (provider === "anthropic") {
        const text = (data.content ?? []).filter((part: any) => part.type === "text").map((part: any) => part.text).join("");
        return { text, input: Number(data.usage?.input_tokens ?? 0), output: Number(data.usage?.output_tokens ?? 0) };
      }
      if (provider === "gemini") {
        const text = (data.candidates?.[0]?.content?.parts ?? []).map((part: any) => part.text ?? "").join("");
        return { text, input: Number(data.usageMetadata?.promptTokenCount ?? 0), output: Number(data.usageMetadata?.candidatesTokenCount ?? 0) };
      }
      const choice = data.choices?.[0]?.message?.content;
      const text = typeof choice === "string" ? choice
        : Array.isArray(choice) ? choice.map((part: any) => part.text ?? "").join("") : "";
      return {
        text, input: Number(data.usage?.prompt_tokens ?? 0),
        output: Number(data.usage?.completion_tokens ?? 0),
      };
    }

    if (action === "provider_test") {
      const provider = cleanString(body.provider, 30);
      const cfg = await providerConfig(provider, cleanString(body.model, 200));
      const result = await callProvider(provider, cfg.key, cfg.model, [
        { role: "user", content: "Reply with exactly: BaeMoo AI connection OK" },
      ]);
      await rest(
        "provider_connections?workspace_id=eq." + workspaceId + "&provider=eq." + provider + "&label=eq.primary",
        "PATCH", { status: "connected", last_tested_at: new Date().toISOString() },
      );
      return json({ ok: true, provider, model: cfg.model, reply: result.text, usage: { input_tokens: result.input, output_tokens: result.output } });
    }

    if (action === "chat") {
      const provider = cleanString(body.provider, 30);
      const message = typeof body.message === "string" ? body.message.trim() : "";
      if (!message || message.length > 30000) return json({ error: "message_length_invalid" }, 400);
      const cfg = await providerConfig(provider, cleanString(body.model, 200));
      let conversationId = cleanString(body.conversation_id, 64);
      if (conversationId) {
        if (!validUuid(conversationId)) return json({ error: "invalid_conversation_id" }, 400);
        const existing = await rest(
          "conversations?select=id&workspace_id=eq." + workspaceId
          + "&user_id=eq." + user.id + "&id=eq." + conversationId + "&limit=1",
        );
        if (!existing?.length) return json({ error: "conversation_not_found" }, 404);
      } else {
        const created = await rest(
          "conversations?select=id", "POST",
          { workspace_id: workspaceId, user_id: user.id, title: message.replace(/\s+/g, " ").slice(0, 100) },
          "return=representation",
        );
        conversationId = created?.[0]?.id;
        if (!validUuid(conversationId)) throw new Error("conversation_create_failed");
      }

      const prior = await rest(
        "messages?select=sender_type,content&workspace_id=eq." + workspaceId
        + "&conversation_id=eq." + conversationId + "&order=created_at.desc&limit=20",
      );
      const history = (prior ?? []).reverse().map((item: any) => ({
        role: item.sender_type === "assistant" || item.sender_type === "agent" ? "assistant" : "user",
        content: String(item.content ?? "").slice(0, 30000),
      }));
      const runRows = await rest(
        "agent_runs?select=id", "POST",
        {
          workspace_id: workspaceId, conversation_id: conversationId, initiated_by: user.id,
          status: "running", started_at: new Date().toISOString(),
          input: { provider, model: cfg.model, message_length: message.length },
        }, "return=representation",
      );
      const runId = runRows?.[0]?.id;
      try {
        const result = await callProvider(provider, cfg.key, cfg.model, [
          { role: "system", content: "You are BaeMoo AI, the personal AI assistant of CGN AI System. Answer in the user's language. Be accurate, practical, and explicit about uncertainty. Do not claim to have executed actions unless tools actually confirm them. You do not have permission to perform external side effects in this chat." },
          ...history,
          { role: "user", content: message },
        ]);
        if (!result.text) throw new Error("provider_returned_empty_response");
        await rest("messages", "POST", [
          {
            workspace_id: workspaceId, conversation_id: conversationId, sender_type: "user",
            sender_user_id: user.id, content: message, content_parts: [],
            model_provider: provider, model_key: cfg.model, token_usage: {}, retrieval_sources: [],
          },
          {
            workspace_id: workspaceId, conversation_id: conversationId, sender_type: "assistant",
            content: result.text, content_parts: [], model_provider: provider, model_key: cfg.model,
            token_usage: { input_tokens: result.input, output_tokens: result.output }, retrieval_sources: [],
          },
        ], "return=minimal");
        await rest("conversations?id=eq." + conversationId + "&workspace_id=eq." + workspaceId, "PATCH", { updated_at: new Date().toISOString() });
        if (validUuid(runId)) {
          await rest("agent_runs?id=eq." + runId, "PATCH", {
            status: "succeeded", output: { reply: result.text }, finished_at: new Date().toISOString(),
            usage: { provider, model: cfg.model, input_tokens: result.input, output_tokens: result.output },
          });
          await rest("usage_events", "POST", {
            workspace_id: workspaceId, user_id: user.id, agent_run_id: runId,
            provider, model_key: cfg.model, input_tokens: result.input, output_tokens: result.output,
            estimated_cost: 0, currency: "USD", metadata: { source: "baemoo-chat" },
          }, "return=minimal");
        }
        return json({
          conversation_id: conversationId, reply: result.text, provider, model: cfg.model,
          usage: { prompt_tokens: result.input, completion_tokens: result.output, total_tokens: result.input + result.output },
          knowledge_sources: [], retrieval: "workspace-chat-history",
        });
      } catch (error) {
        if (validUuid(runId)) {
          await rest("agent_runs?id=eq." + runId, "PATCH", {
            status: "failed", error: { code: "provider_execution_failed", message: safeError(error) },
            finished_at: new Date().toISOString(),
          }).catch(() => null);
        }
        throw error;
      }
    }

    if (action === "conversations_list") {
      const rows = await rest(
        "conversations?select=id,title,created_at,updated_at&workspace_id=eq." + workspaceId
        + "&user_id=eq." + user.id + "&order=updated_at.desc&limit=50",
      );
      return json({ conversations: rows ?? [] });
    }

    if (action === "conversation_get") {
      const conversationId = cleanString(body.conversation_id, 64);
      if (!validUuid(conversationId)) return json({ error: "invalid_conversation_id" }, 400);
      const existing = await rest(
        "conversations?select=id&workspace_id=eq." + workspaceId
        + "&user_id=eq." + user.id + "&id=eq." + conversationId + "&limit=1",
      );
      if (!existing?.length) return json({ error: "conversation_not_found" }, 404);
      const rows = await rest(
        "messages?select=id,sender_type,content,model_provider,model_key,created_at&workspace_id=eq."
        + workspaceId + "&conversation_id=eq." + conversationId + "&order=created_at.asc&limit=200",
      );
      return json({ messages: rows ?? [] });
    }

    if (action === "usage_list") {
      const rows = await rest(
        "usage_events?select=provider,model_key,input_tokens,output_tokens,estimated_cost,created_at"
        + "&workspace_id=eq." + workspaceId + "&user_id=eq." + user.id + "&order=created_at.desc&limit=500",
      );
      const totals = (rows ?? []).reduce((acc: any, item: any) => {
        acc.prompt_tokens += Number(item.input_tokens ?? 0);
        acc.completion_tokens += Number(item.output_tokens ?? 0);
        acc.total_tokens += Number(item.input_tokens ?? 0) + Number(item.output_tokens ?? 0);
        acc.estimated_cost += Number(item.estimated_cost ?? 0);
        return acc;
      }, { prompt_tokens: 0, completion_tokens: 0, total_tokens: 0, estimated_cost: 0 });
      const grouped = new Map<string, any>();
      for (const item of rows ?? []) {
        const key = item.provider + "::" + item.model_key;
        const value = grouped.get(key) ?? { provider: item.provider, model: item.model_key, total_tokens: 0, requests: 0 };
        value.total_tokens += Number(item.input_tokens ?? 0) + Number(item.output_tokens ?? 0);
        value.requests += 1;
        grouped.set(key, value);
      }
      return json({ totals, by_model: [...grouped.values()] });
    }

    return json({ error: "unsupported_action" }, 400);
  } catch (error) {
    const message = safeError(error);
    const providerFailure = message.match(/^provider_request_failed:(\\d{3})(?::(.*))?$/);
    const providerStatus = providerFailure ? Number(providerFailure[1]) : 0;
    const status = providerFailure && providerStatus >= 400 && providerStatus <= 599 ? providerStatus
      : message.includes("workspace_admin_required") ? 403
      : message.includes("provider_not_connected") ? 400
      : message.includes("model_not_allowed") ? 400
      : message.includes("workspace_membership_required") ? 403 : 500;
    return json({
      error: providerFailure ? "provider_request_failed" : message,
      provider_status: providerFailure ? providerStatus : undefined,
      detail: providerFailure ? cleanString(providerFailure[2], 260) : undefined,
      diagnostic: providerFailure ? "The upstream provider rejected the request. Check the provider detail and model/key/billing." : undefined,
    }, status);
  }
});
