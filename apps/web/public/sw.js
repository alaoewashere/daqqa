/* No caching of customer pages, order tokens, or staff responses. */
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',event=>event.waitUntil(self.clients.claim()));
// Persist latest version separately per order, so delayed pushes cannot replace newer states.
function versions(run){return new Promise((resolve,reject)=>{const req=indexedDB.open('daqqa-push',1);req.onupgradeneeded=()=>req.result.createObjectStore('versions');req.onerror=()=>reject(req.error);req.onsuccess=()=>{const db=req.result,tx=db.transaction('versions','readwrite');run(tx.objectStore('versions'));tx.oncomplete=()=>{db.close();resolve()};tx.onerror=()=>{db.close();reject(tx.error)}}})}
self.addEventListener('push',event=>event.waitUntil((async()=>{
 let p;try{p=event.data.json()}catch{return}
 if(!p||typeof p.orderId!=='string'||!Number.isInteger(p.version)||!/^\/o\/[a-f0-9]{64}$/.test(p.url||''))return;
 let fresh=false;await versions(store=>{const req=store.get(p.orderId);req.onsuccess=()=>{if(!req.result||p.version>=req.result.version){fresh=true;store.put({version:p.version,at:Date.now()},p.orderId)}const cursor=store.openCursor();cursor.onsuccess=()=>{const c=cursor.result;if(c){if(c.value.at<Date.now()-86400000)c.delete();c.continue()}}}});
 if(!fresh)return;
 await self.registration.showNotification(p.title,{body:p.body,tag:`order-${p.orderId}`,renotify:p.status==='ready',icon:'/daqqa-mascot.png',vibrate:p.status==='ready'?[200,100,200,100,300]:[],data:{url:p.url},silent:p.status!=='ready'});
})()));
self.addEventListener('notificationclick',event=>{event.notification.close();event.waitUntil((async()=>{const path=event.notification.data?.url;if(!/^\/o\/[a-f0-9]{64}$/.test(path||''))return;const url=new URL(path,self.location.origin).href;const pages=await self.clients.matchAll({type:'window',includeUncontrolled:true});const existing=pages.find(c=>c.url===url);if(existing)await existing.focus();else await self.clients.openWindow(url)})())});
