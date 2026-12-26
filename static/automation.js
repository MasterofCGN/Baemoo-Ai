(() => {
 const URL = window.CGN_SUPABASE_URL;
 const KEY = window.CGN_SUPABASE_PUBLISHABLE_KEY;
 if (!window.supabase || !URL || !KEY) return;
 const client = window.supabase.createClient(URL, KEY, { auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true } });
 window.CGNCloud = client;
 let user = null, workspaceId = null, liveChannel = null;
 const $ = (id) => document.getElementById(id);
 const esc = (v) => String(v ?? "").replace(/[&<>"']/g, c => ({ "&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;" }[c]));
 const note = (id,msg) => { if($(id)) $(id).textContent=msg; };
 const fmt = (v) => v ? new Date(v).toLocaleString() : "—";
 async function getWorkspace() {
   const {data,error}=await client.from("workspace_members").select("workspace_id,role,joined_at").eq("user_id",user.id).order("joined_at",{ascending:true}).limit(1);
   if(error) throw error;
   workspaceId=data?.[0]?.workspace_id ?? null;
   return workspaceId;
 }
 function setAuthStatus(msg) { note("cgnAuthStatus",msg); }
 async function refreshAuth() {
   const {data}=await client.auth.getSession();
   user=data.session?.user ?? null;
   $("cgnAuthSignOut").hidden=!user;
   $("cgnAuthSignIn").hidden=!!user;
   $("cgnAuthSignUp").hidden=!!user;
   $("cgnAuthEmail").hidden=!!user;
   $("cgnAuthPassword").hidden=!!user;
   if(!user){workspaceId=null;setAuthStatus("Not signed in · Sign in or create your owner account");if(liveChannel)client.removeChannel(liveChannel);return}
   setAuthStatus("Signed in: "+user.email+" · Loading workspace…");
   try{await getWorkspace();setAuthStatus(user.email+" · "+(workspaceId?"Workspace connected":"No workspace yet · complete email confirmation then refresh"));if(workspaceId)await loadAll()}catch(e){setAuthStatus("Workspace error: "+e.message)}
 }
 $("cgnAuthSignIn").onclick=async()=>{const email=$("cgnAuthEmail").value.trim(),password=$("cgnAuthPassword").value;if(!email||!password)return setAuthStatus("Enter email and password");const {error}=await client.auth.signInWithPassword({email,password});if(error)return setAuthStatus(error.message);await refreshAuth()};
 $("cgnAuthSignUp").onclick=async()=>{const email=$("cgnAuthEmail").value.trim(),password=$("cgnAuthPassword").value;if(!email||password.length<8)return setAuthStatus("Enter email and a password of at least 8 characters");const {data,error}=await client.auth.signUp({email,password,options:{data:{display_name:email.split("@")[0]}}});if(error)return setAuthStatus(error.message);setAuthStatus(data.session?"Account created · loading workspace":"Account created · check your email to confirm, then sign in")};
 $("cgnAuthSignOut").onclick=async()=>{await client.auth.signOut();if(liveChannel)client.removeChannel(liveChannel);await refreshAuth()};
 client.auth.onAuthStateChange(()=>{setTimeout(refreshAuth,0)});
 $("cgnWorkflowTrigger").onchange=()=>{const v=$("cgnWorkflowTrigger").value;$("cgnIntervalWrap").hidden=v!=="schedule";$("cgnEventWrap").hidden=v!=="event"};
 $("cgnCreateWorkflow").onclick=async()=>{
  if(!workspaceId)return note("cgnWorkflowCreateStatus","Sign in and select a workspace first");
  let steps;try{steps=JSON.parse($("cgnWorkflowSteps").value);if(!Array.isArray(steps)||steps.length>20)throw Error("Steps must be a JSON array with at most 20 items")}catch(e){return note("cgnWorkflowCreateStatus","Invalid steps JSON: "+e.message)}
  const trigger=$("cgnWorkflowTrigger").value, interval=trigger==="schedule"?Math.max(60,Number($("cgnWorkflowInterval").value)*60):null;
  const row={workspace_id:workspaceId,name:$("cgnWorkflowName").value.trim(),description:$("cgnWorkflowDescription").value.trim(),trigger_type:trigger,schedule_interval_seconds:interval,next_run_at:trigger==="schedule"?new Date(Date.now()+interval*1000).toISOString():null,event_type:trigger==="event"?$("cgnWorkflowEvent").value.trim():null,definition:{steps},is_enabled:$("cgnWorkflowEnabled").checked,created_by:user.id};
  if(!row.name)return note("cgnWorkflowCreateStatus","Workflow name is required");
  const {error}=await client.from("automation_workflows").insert(row);
  if(error)return note("cgnWorkflowCreateStatus",error.message);
  note("cgnWorkflowCreateStatus","Workflow saved");$("cgnWorkflowName").value="";await loadWorkflows();
 };
 $("cgnRefreshWorkflows").onclick=loadWorkflows;
 $("cgnRefreshRuntime").onclick=loadRuntime;
 async function loadWorkflows(){
  if(!workspaceId)return;
  const {data,error}=await client.from("automation_workflows").select("*").eq("workspace_id",workspaceId).order("created_at",{ascending:false}).limit(50);
  if(error){note("cgnWorkflowList",error.message);return}
  $("cgnWorkflowList").innerHTML=data.length?data.map(w=>'<div class="cgn-row"><div><b>'+esc(w.name)+'</b><small>'+esc(w.trigger_type)+' · '+(w.is_enabled?"enabled":"paused")+(w.trigger_type==="schedule"?" · every "+Math.round(w.schedule_interval_seconds/60)+"m":"")+'</small><small>Next: '+esc(fmt(w.next_run_at))+'</small></div><div><button data-run-workflow="'+w.id+'" '+(!w.is_enabled?'disabled':'')+'>Run now</button> <button data-toggle-workflow="'+w.id+'" data-enabled="'+w.is_enabled+'">'+(w.is_enabled?"Pause":"Enable")+'</button></div></div>').join(""):"No workflows yet.";
  document.querySelectorAll("[data-run-workflow]").forEach(b=>b.onclick=async()=>{b.disabled=true;const {data,error}=await client.rpc("cgn_enqueue_workflow",{p_workflow_id:b.dataset.runWorkflow,p_input:{source:"automation-studio"}});if(error)alert(error.message);else alert("Queued job: "+data);await loadAll();b.disabled=false});
  document.querySelectorAll("[data-toggle-workflow]").forEach(b=>b.onclick=async()=>{const {error}=await client.from("automation_workflows").update({is_enabled:b.dataset.enabled!=="true"}).eq("id",b.dataset.toggleWorkflow).eq("workspace_id",workspaceId);if(error)alert(error.message);await loadWorkflows()});
 }
 async function loadPlugins(){
  if(!workspaceId)return;
  const [catalog,installed]=await Promise.all([client.from("plugin_catalog").select("*").eq("is_available",true).order("category"),client.from("plugin_installations").select("*").eq("workspace_id",workspaceId)]);
  if(catalog.error||installed.error){note("cgnPluginList",(catalog.error||installed.error).message);return}
  const map=new Map(installed.data.map(x=>[x.plugin_key,x]));
  $("cgnPluginList").innerHTML=catalog.data.map(p=>{const i=map.get(p.plugin_key),on=!!i?.enabled;return '<article class="plugin-card"><div class="cgn-row"><b>'+esc(p.display_name)+'</b><span class="cgn-state '+(on?"online":"")+'">'+(on?"Installed":"Available")+'</span></div><p>'+esc(p.description)+'</p><small>'+esc(p.category)+' · v'+esc(p.version)+' · '+esc(p.runtime)+'</small><p>'+esc((p.capabilities||[]).join(" · "))+'</p><button data-plugin="'+esc(p.plugin_key)+'" data-installed="'+(!!i)+'" data-enabled="'+on+'">'+(on?"Disable":i?"Enable":"Install")+'</button></article>'}).join("");
  document.querySelectorAll("[data-plugin]").forEach(b=>b.onclick=async()=>{const key=b.dataset.plugin,installed=b.dataset.installed==="true",enabled=b.dataset.enabled==="true";let result;if(!installed)result=await client.from("plugin_installations").insert({workspace_id:workspaceId,plugin_key:key,enabled:true,installed_by:user.id});else if(enabled)result=await client.from("plugin_installations").update({enabled:false}).eq("workspace_id",workspaceId).eq("plugin_key",key);else result=await client.from("plugin_installations").update({enabled:true}).eq("workspace_id",workspaceId).eq("plugin_key",key);if(result.error)alert(result.error.message);await loadPlugins()});
 }
 async function loadRuntime(){
  if(!workspaceId)return;
  const [jobs,events,workers]=await Promise.all([
   client.from("runtime_jobs").select("id,job_type,status,attempts,created_at,finished_at,error").eq("workspace_id",workspaceId).order("created_at",{ascending:false}).limit(30),
   client.from("runtime_events").select("id,event_type,source,payload,created_at").eq("workspace_id",workspaceId).order("created_at",{ascending:false}).limit(30),
   client.from("runtime_workers").select("worker_id,worker_name,status,last_heartbeat,metadata").eq("workspace_id",workspaceId).order("last_heartbeat",{ascending:false}).limit(20)
  ]);
  if(jobs.error||events.error||workers.error){note("cgnRuntimeJobs",(jobs.error||events.error||workers.error).message);return}
  const rows=jobs.data; $("cgnQueuedJobs").textContent=rows.filter(x=>x.status==="queued").length;$("cgnRunningJobs").textContent=rows.filter(x=>x.status==="running").length;$("cgnWorkerCount").textContent=workers.data.filter(x=>Date.now()-new Date(x.last_heartbeat).getTime()<180000).length;
  $("cgnRuntimeJobs").innerHTML=rows.length?rows.map(x=>'<div class="cgn-row"><div><b>'+esc(x.job_type)+'</b><small>'+esc(x.id)+' · '+esc(fmt(x.created_at))+'</small></div><span class="cgn-state '+esc(x.status)+'">'+esc(x.status)+'</span></div>').join(""):"No jobs yet.";
  $("cgnRuntimeEvents").innerHTML=events.data.length?events.data.map(x=>'<div class="cgn-row"><div><b>'+esc(x.event_type)+'</b><small>'+esc(x.source)+' · '+esc(fmt(x.created_at))+'</small></div><small>'+esc(JSON.stringify(x.payload).slice(0,120))+'</small></div>').join(""):"No events yet.";
  $("cgnRuntimeWorkers").innerHTML=workers.data.length?workers.data.map(x=>'<div class="cgn-row"><div><b>'+esc(x.worker_name)+'</b><small>'+esc(x.worker_id)+' · '+esc(fmt(x.last_heartbeat))+'</small></div><span class="cgn-state '+esc(x.status)+'">'+esc(x.status)+'</span></div>').join(""):"No worker heartbeat yet. Workers appear after processing a job.";
 }
 async function loadRuns(){
  if(!workspaceId)return;
  const {data,error}=await client.from("automation_runs").select("id,workflow_id,trigger_type,status,created_at,finished_at,error").eq("workspace_id",workspaceId).order("created_at",{ascending:false}).limit(30);
  if(error){note("cgnAutomationRuns",error.message);return}
  $("cgnAutomationRuns").innerHTML=data.length?data.map(x=>'<div class="cgn-row"><div><b>'+esc(x.trigger_type)+' · '+esc(x.workflow_id)+'</b><small>'+esc(fmt(x.created_at))+'</small></div><span class="cgn-state '+esc(x.status)+'">'+esc(x.status)+'</span></div>').join(""):"No runs yet.";
 }
 function connectRealtime(){
  if(!workspaceId)return;if(liveChannel)client.removeChannel(liveChannel);
  liveChannel=client.channel("cgn-workspace-"+workspaceId)
   .on("postgres_changes",{event:"*",schema:"public",table:"runtime_jobs",filter:"workspace_id=eq."+workspaceId},()=>loadRuntime())
   .on("postgres_changes",{event:"*",schema:"public",table:"automation_runs",filter:"workspace_id=eq."+workspaceId},()=>loadRuns())
   .on("postgres_changes",{event:"*",schema:"public",table:"runtime_events",filter:"workspace_id=eq."+workspaceId},()=>loadRuntime())
   .on("postgres_changes",{event:"*",schema:"public",table:"runtime_workers",filter:"workspace_id=eq."+workspaceId},()=>loadRuntime())
   .subscribe(status=>note("cgnRealtimeStatus",status==="SUBSCRIBED"?"REALTIME LIVE":status));
 }
 async function loadAll(){await Promise.all([loadWorkflows(),loadPlugins(),loadRuntime(),loadRuns()]);connectRealtime()}
 window.loadAutomationPage=()=>loadWorkflows();
 window.loadPluginsPage=()=>loadPlugins();
 window.loadRuntimePage=()=>loadRuntime();
 client.auth.getSession().then(refreshAuth);
})();