const CACHE='baeboo-factory-shell-v3';
const ASSETS=['/','/static/style.css','/static/app.js','/static/factory-ui.js','/static/manifest.json'];
self.addEventListener('install',event=>event.waitUntil((async()=>{const c=await caches.open(CACHE);await c.addAll(ASSETS);await self.skipWaiting()})()));
self.addEventListener('activate',event=>event.waitUntil((async()=>{const keys=await caches.keys();await Promise.all(keys.filter(k=>k!==CACHE).map(k=>caches.delete(k)));await self.clients.claim()})()));
self.addEventListener('fetch',event=>{if(event.request.method!=='GET')return;const u=new URL(event.request.url);if(u.pathname.startsWith('/api/')||u.origin!==self.location.origin)return;event.respondWith((async()=>{try{const r=await fetch(event.request);if(r.ok){const c=await caches.open(CACHE);c.put(event.request,r.clone())}return r}catch(e){const cached=await caches.match(event.request);if(cached)return cached;throw e}})())});
