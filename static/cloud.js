(() => {
  const client = window.CGNCloud || window.supabase?.createClient(window.CGN_SUPABASE_URL, window.CGN_SUPABASE_PUBLISHABLE_KEY, { auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true } });
  if (!client) return;
  window.CGNCloud = client;
  const $ = (id) => document.getElementById(id);
  const esc = (value) => String(value ?? "").replace(/[&<>"']/g, (c) => ({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
  const labels = {openai:"OpenAI",anthropic:"Anthropic Claude",gemini:"Google Gemini",deepseek:"DeepSeek",openrouter:"OpenRouter"};
  const examples = {openai:"gpt-4.1-mini",anthropic:"claude-3-5-haiku-latest",gemini:"gemini-2.5-flash",deepseek:"deepseek-chat",openrouter:"provider/model"};
  let currentUser=null, workspaceId=null, providerRows=[], conversationId=null;
  async function invoke(action,payload={}) {
    if(!workspaceId) throw new Error("ยังไม่มี Workspace กรุณาลงชื่อเข้าใช้และยืนยันอีเมลก่อน");
    const {data,error}=await client.functions.invoke("cgn-ai-gateway",{body:{action,workspace_id:workspaceId,...payload}});
    if(error){let message=error.message||"Gateway request failed";try{if(error.context?.json){const body=await error.context.json();message=[body.error,body.provider_status?"HTTP "+body.provider_status:"",body.detail||""].filter(Boolean).join(" · ")||message}}catch{}throw new Error(message)}
    if(data?.error)throw new Error([data.error,data.provider_status?"HTTP "+data.provider_status:"",data.detail||""].filter(Boolean).join(" · "));return data;
  }
  function status(message){if($("runtimeLabel"))$("runtimeLabel").textContent="Supabase Cloud Runtime";if($("systemStateText"))$("systemStateText").textContent=workspaceId?"Cloud connected":"Sign-in required";if($("factoryStatus"))$("factoryStatus").textContent=message;if($("cgnAuthStatus")&&currentUser&&workspaceId)$("cgnAuthStatus").textContent=currentUser.email+" · Workspace connected"}
  async function resolveWorkspace(){
    const {data:sessionData}=await client.auth.getSession();currentUser=sessionData.session?.user??null;workspaceId=null;window.CGNCloudWorkspaceId=null;
    if(!currentUser){status("ยังไม่ได้ลงชื่อเข้าใช้ · Sign in to start BaeMoo AI");return}
    const {data,error}=await client.from("workspace_members").select("workspace_id,role,joined_at").eq("user_id",currentUser.id).order("joined_at",{ascending:true}).limit(1);
    if(error)throw error;workspaceId=data?.[0]?.workspace_id??null;window.CGNCloudWorkspaceId=workspaceId;
    status(workspaceId?"Cloud connected · "+currentUser.email:"บัญชีเข้าสู่ระบบแล้ว · รอ Workspace provisioning");
    if(workspaceId)await refreshDashboard();
  }
  async function refreshDashboard(){
    if(!workspaceId)return;try{
      const [p,u,c]=await Promise.all([invoke("providers_list"),invoke("usage_list"),invoke("conversations_list")]);providerRows=p.providers||[];
      const connected=providerRows.filter(x=>x.status==="connected").length;
      if($("connectedProviders"))$("connectedProviders").textContent=String(connected);
      if($("activeConversations"))$("activeConversations").textContent=String((c.conversations||[]).length);
      if($("totalTokenUsage"))$("totalTokenUsage").textContent=Number(u.totals?.total_tokens||0).toLocaleString();
      status("Cloud ready · "+connected+" provider(s)");
    }catch(e){status("Cloud: "+e.message)}
  }
  async function renderProviders(){
    const root=$("providerCards");if(!root)return;
    if(!currentUser||!workspaceId){root.innerHTML='<div class="notice-panel">ลงชื่อเข้าใช้และสร้าง Workspace ก่อนจึงจะเชื่อมต่อ API ได้</div>';return}
    root.innerHTML='<div class="note">กำลังโหลด Provider Connections…</div>';
    try{
      const data=await invoke("providers_list");providerRows=data.providers||[];const selected=providerRows.find(x=>x.provider===$("provider")?.value&&x.status==="connected")||providerRows.find(x=>x.status==="connected");if(selected&&$("provider")){$("provider").value=selected.provider;if($("model")&&!$("model").value.trim())$("model").value=selected.allowed_models?.[0]||"";}const map=new Map(providerRows.map(x=>[x.provider,x]));
      root.innerHTML=Object.keys(labels).map(p=>{
        const row=map.get(p),model=row?.allowed_models?.[0]||"",connected=row?.status==="connected";
        return '<article class="provider-card"><div class="provider-head"><b>'+labels[p]+'</b><span class="soft-tag">'+(connected?"CONNECTED":"NOT CONNECTED")+'</span></div>'+
        '<label>Model ID<input data-model="'+p+'" value="'+esc(model)+'" placeholder="'+esc(examples[p])+'"></label>'+
        '<label>API Key<input type="password" autocomplete="new-password" data-key="'+p+'" placeholder="'+(connected?"ใส่คีย์ใหม่เพื่อเปลี่ยน (ไม่แสดงคีย์เดิม)":"วาง API Key ที่นี่")+'"></label>'+
        '<div class="provider-actions"><button data-save="'+p+'">Save securely</button><button data-test="'+p+'"'+(!connected?" disabled":"")+'>Test</button><button data-delete="'+p+'"'+(!connected?" disabled":"")+'>Disconnect</button></div>'+
        '<small class="note">เก็บใน Supabase Vault แบบเข้ารหัส · ใช้ได้เฉพาะ Workspace นี้</small></article>';
      }).join("");
      root.querySelectorAll("[data-save]").forEach(b=>b.onclick=async()=>{const p=b.dataset.save,k=root.querySelector('[data-key="'+p+'"]').value.trim(),m=root.querySelector('[data-model="'+p+'"]').value.trim();if(!k||!m)return alert("กรุณากรอก API Key และ Model ID");b.disabled=true;try{await invoke("provider_save",{provider:p,api_key:k,model:m});root.querySelector('[data-key="'+p+'"]').value="";if($("provider"))$("provider").value=p;if($("model"))$("model").value=m;await renderProviders();await refreshDashboard();alert("บันทึก Provider ใน Vault สำเร็จ")}catch(e){alert("บันทึกไม่สำเร็จ: "+e.message)}finally{b.disabled=false}});
      root.querySelectorAll("[data-test]").forEach(b=>b.onclick=async()=>{const p=b.dataset.test,m=root.querySelector('[data-model="'+p+'"]').value.trim();b.disabled=true;try{const r=await invoke("provider_test",{provider:p,model:m});alert("เชื่อมต่อสำเร็จ · "+r.model+"\n"+(r.reply||"Provider responded"));await renderProviders()}catch(e){alert("ทดสอบไม่สำเร็จ: "+e.message)}finally{b.disabled=false}});
      root.querySelectorAll("[data-delete]").forEach(b=>b.onclick=async()=>{const p=b.dataset.delete;if(!confirm("ต้องการลบ API Key ของ "+labels[p]+" จาก Vault หรือไม่?"))return;b.disabled=true;try{await invoke("provider_delete",{provider:p});await renderProviders();await refreshDashboard()}catch(e){alert("ลบไม่สำเร็จ: "+e.message)}finally{b.disabled=false}});
      if($("provider"))$("provider").onchange=()=>{const row=providerRows.find(x=>x.provider===$("provider").value);if($("model")&&row?.allowed_models?.[0])$("model").value=row.allowed_models[0]};
    }catch(e){root.innerHTML='<div class="notice-panel">Provider Gateway: '+esc(e.message)+'</div>'}
  }
  async function cloudSend(){
    const prompt=$("prompt"),message=prompt?.value.trim();if(!message)return;if(!currentUser||!workspaceId)return alert("กรุณาลงชื่อเข้าใช้ BaeMoo AI ก่อน");
    const provider=$("provider")?.value||"openai",model=$("model")?.value.trim()||"";prompt.value="";window.addMessage?.("user",message);
    const reply=window.addMessage?.("assistant","กำลังส่งคำขอไปยัง Cloud Runtime…"),button=$("send");if(button)button.disabled=true;
    try{const r=await invoke("chat",{provider,model,message,conversation_id:conversationId});conversationId=r.conversation_id;window.CGNConversationId=conversationId;if(reply)reply.textContent=r.reply;
      if(reply?.parentElement){const meta=document.createElement("div");meta.className="msgmeta";meta.textContent=r.provider+" · "+r.model+" · "+Number(r.usage?.total_tokens||0).toLocaleString()+" tokens";reply.parentElement.append(meta)}
      await Promise.all([cloudLoadHistory(),loadUsage()]);
    }catch(e){if(reply){reply.textContent="เกิดข้อผิดพลาด: "+e.message;reply.classList.add("error")}}finally{if(button)button.disabled=false}
  }
  function cloudResetChat(){conversationId=null;window.CGNConversationId=null;if($("messages"))$("messages").innerHTML='<div class="welcome"><div class="welcome-orb">✦</div><h2>What should we build today?</h2><p>เริ่มต้นสนทนากับ BaeMoo AI ผ่านโมเดลที่เชื่อมต่อ</p><div class="suggestions"><button data-prompt="ช่วยออกแบบ AI Factory สำหรับโครงการนี้">ออกแบบ AI Factory</button><button data-prompt="ช่วยวิเคราะห์และออกแบบ Agent Team">สร้าง Agent Team</button><button data-prompt="ช่วยวางแผนการสร้าง Model">วางแผน Model</button></div></div>';document.querySelectorAll("[data-prompt]").forEach(b=>b.onclick=()=>{$("prompt").value=b.dataset.prompt;$("prompt").focus()})}
  async function cloudLoadHistory(){const root=$("history");if(!root||!currentUser||!workspaceId)return;try{const data=await invoke("conversations_list");root.innerHTML="";(data.conversations||[]).forEach(item=>{const b=document.createElement("button");b.textContent=item.title||"New conversation";b.title=item.title||"";b.onclick=async()=>{try{const r=await invoke("conversation_get",{conversation_id:item.id});conversationId=item.id;window.CGNConversationId=item.id;if($("messages"))$("messages").innerHTML="";(r.messages||[]).forEach(m=>window.addMessage?.(["assistant","agent"].includes(m.sender_type)?"assistant":"user",m.content,m.model_provider?m.model_provider+" · "+(m.model_key||""):""));document.querySelector('.nav[data-page="chat"]')?.click()}catch(e){alert("เปิดบทสนทนาไม่สำเร็จ: "+e.message)}};root.append(b)})}catch{}}
  async function loadUsage(){if(!workspaceId)return;try{const d=await invoke("usage_list"),t=d.totals||{};if($("totalTokens"))$("totalTokens").textContent=Number(t.total_tokens||0).toLocaleString();if($("promptTokens"))$("promptTokens").textContent=Number(t.prompt_tokens||0).toLocaleString();if($("completionTokens"))$("completionTokens").textContent=Number(t.completion_tokens||0).toLocaleString();if($("totalTokenUsage"))$("totalTokenUsage").textContent=Number(t.total_tokens||0).toLocaleString();if($("usageRows"))$("usageRows").innerHTML=(d.by_model||[]).map(x=>'<div class="usageRow"><span>'+esc(x.provider)+" · "+esc(x.model)+'</span><b>'+Number(x.total_tokens||0).toLocaleString()+" tokens · "+Number(x.requests||0)+" requests</b></div>").join("")||"ยังไม่มีข้อมูลการใช้งาน"}catch(e){if($("usageRows"))$("usageRows").textContent=e.message}}
  window.renderProviders=renderProviders;window.loadUsage=loadUsage;window.loadHistory=cloudLoadHistory;window.resetChat=cloudResetChat;window.send=cloudSend;
  if($("send"))$("send").onclick=cloudSend;if($("newChat"))$("newChat").onclick=cloudResetChat;
  if($("prompt"))$("prompt").addEventListener("keydown",e=>{if(e.key==="Enter"&&!e.shiftKey){e.preventDefault();e.stopImmediatePropagation();cloudSend()}},true);
  client.auth.onAuthStateChange(()=>setTimeout(()=>resolveWorkspace().then(async()=>{if(workspaceId)await Promise.all([renderProviders(),cloudLoadHistory(),loadUsage()])}).catch(e=>status("Cloud error · "+e.message)),0));
  resolveWorkspace().then(async()=>{if(workspaceId)await Promise.all([renderProviders(),cloudLoadHistory(),loadUsage()])}).catch(e=>status("Cloud error · "+e.message));
})();