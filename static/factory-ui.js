(() => {
 const $ = (s) => document.querySelector(s);
 const $$ = (s) => [...document.querySelectorAll(s)];
 const titles = {factory:"Factory Overview",chat:"Command Center",agents:"Agent Workforce",models:"Model Creation Lab",data:"Data Factory",knowledge:"Knowledge Hub",evaluation:"Evaluation Center",deployment:"Deployment & Runtime",connections:"API / Connectors",usage:"Usage & Cost",governance:"Governance & Safety",updates:"Application Updates"};
 let language="th";
 function showPage(name) {
   const target=$("#"+name+"Page");
   if(!target)return;
   $$(".page").forEach(p=>p.classList.remove("show"));
   target.classList.add("show");
   $$(".nav").forEach(n=>n.classList.toggle("active",n.dataset.page===name));
   $("#pageTitle").textContent=titles[name]||name;
   $("#sidebar")?.classList.remove("open");
   if(name==="connections"&&typeof window.renderProviders==="function")window.renderProviders();
   if(name==="usage"&&typeof window.loadUsage==="function")window.loadUsage();
   if(name==="chat"&&typeof window.loadHistory==="function")window.loadHistory();
   if(name==="factory")refreshDashboard();
 }
 async function refreshDashboard(){
   try{
     const r=await fetch("/api/status",{cache:"no-store"});
     if(!r.ok)throw new Error("API unavailable");
     const s=await r.json(),connected=(s.providers||[]).filter(p=>p.connected).length;
     $("#connectedProviders").textContent=String(connected);
     $("#activeConversations").textContent=Number(s.conversations||0).toLocaleString();
     $("#totalTokenUsage").textContent=Number(s.usage?.t||0).toLocaleString();
     $("#factoryStatus").textContent="API online · "+connected+" provider(s)";
     $("#runtimeLabel").textContent="Local runtime connected";
     $("#systemStateText").textContent="API connected";
     if($("#version"))$("#version").textContent="v"+(s.version||"2.0.0");
   }catch(e){
     $("#factoryStatus").textContent="API not reachable";
     $("#runtimeLabel").textContent="Runtime unavailable";
     $("#systemStateText").textContent="Connection issue";
   }
 }
 $$(".nav[data-page]").forEach(b=>{b.onclick=()=>showPage(b.dataset.page)});
 $$("[data-go]").forEach(b=>{b.addEventListener("click",()=>showPage(b.dataset.go))});
 $$("[data-task]").forEach(b=>{b.addEventListener("click",()=>{showPage("chat");$("#prompt").value=b.dataset.task;$("#prompt").focus()})});
 $$("[data-agent]").forEach(b=>{b.onclick=()=>{showPage("chat");$("#prompt").value=b.dataset.agent+"\n";$("#prompt").focus()}});
 $("#newChat")?.addEventListener("click",()=>{if(typeof window.resetChat==="function")window.resetChat();showPage("chat")});
 $("#menuBtn")?.addEventListener("click",()=>$("#sidebar")?.classList.toggle("open"));
 $("#langToggle")?.addEventListener("click",()=>{
   language=language==="th"?"en":"th";
   document.documentElement.lang=language;
   $$("[data-th][data-en]").forEach(el=>el.textContent=el.getAttribute("data-"+language));
   $("#langToggle").innerHTML=language==="th"?"TH <span>/</span> EN":"EN <span>/</span> TH";
   const active=$(".page.show")?.id.replace("Page","");
   const th={factory:"ภาพรวม Factory",chat:"สั่งงาน AI",agents:"กองทัพ Agent",models:"ห้องปฏิบัติการ Model",data:"โรงงานข้อมูล",knowledge:"คลังความรู้",evaluation:"ศูนย์ประเมินผล",deployment:"ติดตั้งและ Runtime",connections:"API / Connectors",usage:"Usage & Cost",governance:"Governance & Safety",updates:"App Updates"};
   $("#pageTitle").textContent=language==="th"?(th[active]||"Baeboo AI"):(titles[active]||"Baeboo AI");
 });
 showPage("factory");
 setTimeout(refreshDashboard,100);
})();