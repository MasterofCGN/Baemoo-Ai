const $=s=>document.querySelector(s), $$=s=>[...document.querySelectorAll(s)];const esc=s=>String(s??'').replace(/[&<>\"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','\"':'&quot;',"'":'&#39;'}[c]));let currentConversation=null,providers=[];
function toast(t){const el=$('#toast');el.textContent=t;el.classList.add('show');setTimeout(()=>el.classList.remove('show'),2600)}
async function api(url,opts={}){const r=await fetch(url,{headers:{'Content-Type':'application/json'},...opts});let d={};try{d=await r.json()}catch{}if(!r.ok)throw Error(d.detail||'Request failed');return d}
function page(name){$$('.page').forEach(x=>x.classList.remove('show'));$('#'+name+'Page').classList.add('show');$$('.nav').forEach(x=>x.classList.toggle('active',x.dataset.page===name));$('#pageTitle').textContent=({chat:'AI Chat',connections:'API Connections',usage:'Credits & Usage',agents:'AI Agents',updates:'App Updates',automations:'Automation Studio',plugins:'Plugin Hub',runtime:'Runtime & Realtime'})[name];if(name==='connections')renderProviders();if(name==='usage')loadUsage();if(name==='chat')loadHistory();if(name==='knowledge')loadKnowledge();if(name==='automations')window.loadAutomationPage?.();if(name==='plugins')window.loadPluginsPage?.();if(name==='runtime')window.loadRuntimePage?.()}
$$('.nav').forEach(b=>b.onclick=()=>page(b.dataset.page));$('#menuBtn').onclick=()=>$('.sidebar').classList.toggle('open');
function addMessage(role,text,meta=''){const wrap=$('#messages');const welcome=wrap.querySelector('.welcome');if(welcome)welcome.remove();const el=document.createElement('div');el.className='msg '+role;const av=document.createElement('div');av.className='avatar';av.textContent=role==='user'?'YOU':'B';const body=document.createElement('div');const bubble=document.createElement('div');bubble.className='bubble';bubble.textContent=text;body.append(bubble);if(meta){const m=document.createElement('div');m.className='msgmeta';m.textContent=meta;body.append(m)}el.append(av,body);wrap.append(el);wrap.scrollTop=wrap.scrollHeight;return bubble}
function resetChat(){currentConversation=null;$('#messages').innerHTML='<div class="welcome"><div class="orb">✦</div><h2>What can I help you build?</h2><p>ถามคำถาม วิเคราะห์ข้อมูล เขียนโค้ด วางแผน หรือสร้างไอเดียได้เลย</p><div class="suggestions"><button data-prompt="ช่วยวางแผนโปรเจกต์ใหม่แบบครบระบบ">วางแผนโปรเจกต์</button><button data-prompt="อธิบายเรื่องนี้ให้เข้าใจง่าย พร้อมตัวอย่าง">อธิบายและเรียนรู้</button><button data-prompt="ช่วยตรวจและปรับปรุงโค้ดของฉัน">ตรวจโค้ด</button></div></div>';bindSuggestions()}
async function send(){const text=$('#prompt').value.trim();if(!text)return;const provider=$('#provider').value,model=$('#model').value.trim();$('#prompt').value='';addMessage('user',text);const bubble=addMessage('assistant','กำลังประมวลผล…');$('#send').disabled=true;try{const d=await api('/api/chat',{method:'POST',body:JSON.stringify({conversation_id:currentConversation,provider,model: model||undefined,message:text})});currentConversation=d.conversation_id;bubble.textContent=d.reply;const meta=document.createElement('div');meta.className='msgmeta';meta.textContent=`${d.provider} · ${d.model} · ${d.usage.total_tokens.toLocaleString()} tokens`+(d.knowledge_sources?.length?` · Knowledge: ${d.knowledge_sources.map(x=>x.source_id+': '+x.filename).join(', ')}`:'');bubble.parentElement.append(meta);loadHistory();loadUsage()}catch(e){bubble.textContent='เกิดข้อผิดพลาด: '+e.message;bubble.classList.add('error')}finally{$('#send').disabled=false}}
$('#send').onclick=send;$('#prompt').addEventListener('keydown',e=>{if(e.key==='Enter'&&!e.shiftKey){e.preventDefault();send()}});$('#newChat').onclick=resetChat;
function bindSuggestions(){$$('[data-prompt]').forEach(b=>b.onclick=()=>{$('#prompt').value=b.dataset.prompt;$('#prompt').focus()})}bindSuggestions();
async function loadHistory(){try{const rows=await api('/api/conversations');$('#history').innerHTML='';rows.forEach(r=>{const b=document.createElement('button');b.textContent=r.title;b.onclick=async()=>{currentConversation=r.id;const msgs=await api('/api/conversations/'+r.id);$('#messages').innerHTML='';msgs.forEach(m=>addMessage(m.role,m.content,m.provider?`${m.provider} · ${m.model}`:''));page('chat')};$('#history').append(b)})}catch{}}
async function renderProviders(){providers=await api('/api/status').then(x=>x.providers);const labels={openai:'OpenAI',anthropic:'Anthropic Claude',gemini:'Google Gemini',deepseek:'DeepSeek',openrouter:'OpenRouter',custom:'Custom OpenAI-compatible'};$('#providerCards').innerHTML='';providers.forEach(p=>{const card=document.createElement('div');card.className='provider';card.innerHTML=`<div class="providerHead"><b>${labels[p.id]}</b><span class="pill ${p.connected?'on':''}">${p.connected?'Connected':'Not connected'}</span></div><label>API Key<input type="password" autocomplete="off" placeholder="วาง API key" data-key="${p.id}"></label><label>Model<input placeholder="เช่น gpt-4.1-mini" value="${esc(p.model||'')}" data-model="${p.id}"></label>${p.id==='custom'?`<label>Base URL<input placeholder="https://your-api.example/v1" data-base="${p.id}"></label>`:''}<div class="providerActions"><button data-save="${p.id}">Save connection</button><button data-test="${p.id}">Test</button><button data-delete="${p.id}">Disconnect</button></div>`;$('#providerCards').append(card)});$$('[data-save]').forEach(b=>b.onclick=async()=>{const p=b.dataset.save,key=$(`[data-key="${p}"]`).value,model=$(`[data-model="${p}"]`).value,base=$(`[data-base="${p}"]`)?.value||null;if(!key||!model)return toast('กรุณากรอก API key และ Model');try{await api('/api/providers/'+p,{method:'POST',body:JSON.stringify({api_key:key,model,base_url:base})});toast('บันทึกการเชื่อมต่อแล้ว');renderProviders()}catch(e){toast(e.message)}});$$('[data-test]').forEach(b=>b.onclick=async()=>{try{const d=await api('/api/providers/'+b.dataset.test+'/test',{method:'POST'});toast('เชื่อมต่อสำเร็จ · '+d.reply)}catch(e){toast(e.message)}});$$('[data-delete]').forEach(b=>b.onclick=async()=>{if(confirm('ต้องการลบการเชื่อมต่อนี้หรือไม่?')){await api('/api/providers/'+b.dataset.delete,{method:'DELETE'});renderProviders();toast('ยกเลิกการเชื่อมต่อแล้ว')}})}
async function loadUsage(){try{const d=await api('/api/usage');$('#totalTokens').textContent=d.totals.total_tokens.toLocaleString();$('#promptTokens').textContent=d.totals.prompt_tokens.toLocaleString();$('#completionTokens').textContent=d.totals.completion_tokens.toLocaleString();$('#usageRows').innerHTML=d.by_model.length?d.by_model.map(x=>`<div class="usageRow"><span>${x.provider} · ${x.model}</span><b>${x.total_tokens.toLocaleString()} tokens</b></div>`).join(''):'ยังไม่มีข้อมูลการใช้งาน'}catch{}}
$('#checkUpdate').onclick=async()=>{const owner=$('#ghOwner').value.trim(),repo=$('#ghRepo').value.trim();if(!owner||!repo)return toast('กรุณากรอก GitHub owner และ repository');$('#updateResult').textContent='กำลังตรวจสอบ…';try{const d=await api(`/api/update/check?owner=${encodeURIComponent(owner)}&repo=${encodeURIComponent(repo)}`);$('#updateResult').innerHTML=`Current: ${d.current_version}<br>Latest: <b>${d.latest_version}</b><br>${d.update_available?'พบเวอร์ชันใหม่':'ใช้งานเวอร์ชันล่าสุดแล้ว'}<br><a target="_blank" rel="noopener" href="${d.html_url}">เปิด Release บน GitHub</a><br><pre>${esc((d.release_notes||'ไม่มี release notes').slice(0,1800))}</pre><small>${d.security}</small>`}catch(e){$('#updateResult').textContent=e.message}};
$('#stageUpdate').onclick=async()=>{try{const d=await api('/api/update/stage',{method:'POST',body:JSON.stringify({url:$('#updateUrl').value.trim(),sha256:$('#updateHash').value.trim()})});toast(d.message)}catch(e){toast(e.message)}};
$$('[data-agent]').forEach(b=>b.onclick=()=>{page('chat');$('#prompt').value=b.dataset.agent+'\n';$('#prompt').focus()});
async function init(){if(window.CGN_CLOUD_MODE)return;try{const s=await api('/api/status');$('#version').textContent='v'+s.version;await loadHistory();const configured=s.providers.find(x=>x.connected);if(configured){$('#provider').value=configured.id;$('#model').value=configured.model||''}}catch(e){toast(e.message)}}
if(!window.CGN_CLOUD_MODE){const es=new EventSource('/api/usage/events');es.onmessage=e=>{try{const d=JSON.parse(e.data);if($('#usagePage').classList.contains('show'))loadUsage()}catch{}};}
if('serviceWorker' in navigator)navigator.serviceWorker.register('/static/sw.js').catch(()=>{});init();


async function loadKnowledge(){
 try{
  const docs=await api('/api/knowledge/documents');
  $('#knowledgeDocuments').innerHTML=docs.length?docs.map(d=>`<div class="knowledge-doc-row"><div><b>${esc(d.filename)}</b><small>${Number(d.chunk_count).toLocaleString()} chunks · ${Number(d.byte_size).toLocaleString()} bytes · ${esc(d.sha256.slice(0,12))}…</small></div><button class="danger-small" data-knowledge-delete="${d.id}">Delete</button></div>`).join(''):'No documents indexed yet.';
  $$('[data-knowledge-delete]').forEach(b=>b.onclick=async()=>{if(!confirm('Delete this knowledge document and its indexed chunks?'))return;try{await api('/api/knowledge/documents/'+b.dataset.knowledgeDelete,{method:'DELETE'});toast('Document deleted');loadKnowledge()}catch(e){toast(e.message)}});
 }catch(e){$('#knowledgeDocuments').textContent=e.message}
}
$('#knowledgeFile')?.addEventListener('change',e=>{$('#knowledgeFileName').textContent=e.target.files?.[0]?.name||'ยังไม่ได้เลือกไฟล์'});
$('#knowledgeImport')?.addEventListener('click',async()=>{
 const file=$('#knowledgeFile').files?.[0];if(!file)return toast('กรุณาเลือกไฟล์ก่อน');
 const status=$('#knowledgeImportStatus');status.textContent='กำลังนำเข้าและจัดทำดัชนี…';$('#knowledgeImport').disabled=true;
 try{
  const form=new FormData();form.append('file',file);
  const response=await fetch('/api/knowledge/import',{method:'POST',body:form});
  let data={};try{data=await response.json()}catch{}
  if(!response.ok)throw Error(data.detail||'Import failed');
  status.textContent=`นำเข้าแล้ว ${data.imported_count} ไฟล์ · ข้าม ${data.skipped_count} ไฟล์`;
  if(data.skipped?.length)status.textContent+=' · ตรวจรายการที่ข้ามในผลตอบกลับ API';
  $('#knowledgeFile').value='';$('#knowledgeFileName').textContent='ยังไม่ได้เลือกไฟล์';loadKnowledge();toast('Knowledge import completed');
 }catch(e){status.textContent='Import error: '+e.message}finally{$('#knowledgeImport').disabled=false}
});
async function searchKnowledge(){
 const q=$('#knowledgeQuery').value.trim();if(!q)return toast('กรุณากรอกคำค้น');
 const box=$('#knowledgeResults');box.textContent='กำลังค้นหา…';
 try{const d=await api('/api/knowledge/search?q='+encodeURIComponent(q)+'&limit=8');
  box.innerHTML=d.results.length?d.results.map(x=>`<article class="knowledge-hit"><div><b>${esc(x.filename)}</b><small>Chunk ${x.chunk_index+1} · ${esc(x.sha256.slice(0,12))}…</small></div><p>${esc(x.content)}</p></article>`).join(''):'ไม่พบข้อความที่ตรงกันในคลังความรู้';
 }catch(e){box.textContent=e.message}
}
$('#knowledgeSearch')?.addEventListener('click',searchKnowledge);
$('#knowledgeQuery')?.addEventListener('keydown',e=>{if(e.key==='Enter')searchKnowledge()});
$('#refreshKnowledge')?.addEventListener('click',loadKnowledge);

$('#knowledgeEvaluate')?.addEventListener('click',async()=>{
 const output=$('#knowledgeEvalResults');let cases,k;
 try{cases=JSON.parse($('#knowledgeEvalCases').value);k=Number($('#knowledgeEvalK').value)}catch(e){output.textContent='JSON ไม่ถูกต้อง: '+e.message;return}
 output.textContent='กำลังประเมินคุณภาพการค้นคืน…';$('#knowledgeEvaluate').disabled=true;
 try{
  const d=await api('/api/knowledge/evaluate',{method:'POST',body:JSON.stringify({cases,k})});
  const metrics=[['Hit Rate@'+d.k,d.hit_rate_at_k],['Recall@'+d.k,d.recall_at_k],['Precision@'+d.k,d.precision_at_k],['MRR',d.mrr]];
  output.innerHTML='<div class="eval-metrics">'+metrics.map(([label,value])=>'<div><small>'+esc(label)+'</small><b>'+Number(value).toFixed(3)+'</b></div>').join('')+'</div>'+
   '<div class="eval-case-list">'+d.results.map(item=>'<article><div><b>Case '+item.case+' · '+(item.hit?'HIT':'MISS')+'</b><small>'+esc(item.query)+'</small></div><p>Expected: '+item.expected_count+' · Recall: '+item.recall_at_k.toFixed(3)+' · MRR: '+item.reciprocal_rank.toFixed(3)+'</p><small>Retrieved: '+(item.retrieved.map(x=>esc(x.filename)).join(', ')||'none')+'</small></article>').join('')+'</div>'+
   '<small class="eval-note">Metrics are computed against your expected documents. Retrieval engine: '+esc(d.retrieval)+'</small>';
 }catch(e){output.textContent='Evaluation error: '+e.message}
 finally{$('#knowledgeEvaluate').disabled=false}
});


