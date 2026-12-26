const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type, x-cgn-worker-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });
}
function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceKey) return json({ error: "runtime_environment_missing" }, 503);
  const headers = { "apikey": serviceKey, "Authorization": "Bearer " + serviceKey, "Content-Type": "application/json" };
  async function rpc(name: string, body: Record<string, unknown>) {
    const response = await fetch(supabaseUrl + "/rest/v1/rpc/" + name, { method: "POST", headers, body: JSON.stringify(body) });
    const text = await response.text();
    if (!response.ok) throw new Error(name + " failed (" + response.status + "): " + text.slice(0, 500));
    return text ? JSON.parse(text) : null;
  }
  const supplied = req.headers.get("x-cgn-worker-secret") ?? "";
  let expected = "";
  try { expected = await rpc("cgn_runtime_worker_secret", {}) as string; }
  catch (error) { return json({ error: "worker_secret_lookup_failed", detail: String(error).slice(0, 300) }, 503); }
  if (!expected || !constantTimeEqual(supplied, expected)) return json({ error: "unauthorized" }, 401);
  let limit = 10;
  const body = await req.json().catch(() => ({}));
  if (Number.isInteger(body?.limit)) limit = Math.max(1, Math.min(25, body.limit));
  const workerId = "edge-" + crypto.randomUUID();
  let jobs: any[];
  try { jobs = await rpc("cgn_claim_runtime_jobs", { p_limit: limit, p_worker_id: workerId }) ?? []; }
  catch (error) { return json({ error: "claim_failed", detail: String(error).slice(0, 500) }, 500); }
  const results: any[] = [];
  for (const job of jobs) {
    let result: Record<string, unknown> = {};
    let failure: Record<string, unknown> | null = null;
    try {
      await rpc("cgn_runtime_worker_heartbeat", {
        p_workspace_id: job.workspace_id, p_worker_id: workerId,
        p_worker_name: "CGN Supabase Edge Runtime", p_status: "online",
        p_metadata: { job_id: job.id, runtime: "supabase-edge", version: "1.0.0" },
      });
      if (job.job_type === "automation") {
        const steps = Array.isArray(job.payload?.steps) ? job.payload.steps : [];
        if (steps.length > 20) throw new Error("workflow_step_limit_exceeded");
        const stepResults = [];
        for (let index = 0; index < steps.length; index++) {
          const step = steps[index] ?? {};
          const action = String(step.action ?? "");
          if (action === "noop" || action === "health_check") {
            stepResults.push({ index, action, status: "succeeded" });
          } else if (action === "emit_event") {
            const eventType = String(step.event_type ?? "automation.step.completed");
            if (!/^[a-zA-Z0-9._:-]{1,120}$/.test(eventType)) throw new Error("invalid_event_type");
            const eventResponse = await fetch(supabaseUrl + "/rest/v1/runtime_events", {
              method: "POST", headers: { ...headers, "Prefer": "return=minimal" },
              body: JSON.stringify({ workspace_id: job.workspace_id, event_type: eventType, source: "automation",
                payload: step.payload && typeof step.payload === "object" ? step.payload : {}, correlation_id: job.id }),
            });
            if (!eventResponse.ok) throw new Error("event_insert_failed:" + eventResponse.status);
            stepResults.push({ index, action, status: "succeeded", event_type: eventType });
          } else {
            throw new Error("unsupported_workflow_action:" + (action || "missing"));
          }
        }
        result = { workflow_id: job.payload?.workflow_id ?? null, steps_completed: stepResults.length, steps: stepResults };
      } else if (job.job_type === "health_check") {
        result = { status: "healthy", checked_at: new Date().toISOString() };
      } else {
        throw new Error("unsupported_job_type:" + job.job_type);
      }
    } catch (error) { failure = { code: "runtime_execution_failed", message: String(error).slice(0, 1000) }; }
    try {
      const ok = await rpc("cgn_complete_runtime_job", { p_job_id: job.id, p_worker_id: workerId,
        p_status: failure ? "failed" : "succeeded", p_result: failure ? null : result, p_error: failure });
      results.push({ job_id: job.id, status: failure ? "failed_or_retrying" : "succeeded", acknowledged: ok });
    } catch (error) {
      results.push({ job_id: job.id, status: "completion_write_failed", error: String(error).slice(0, 300) });
    }
  }
  return json({ ok: true, worker_id: workerId, claimed: jobs.length,
    completed: results.filter((item) => item.status === "succeeded").length,
    results, processed_at: new Date().toISOString() });
});