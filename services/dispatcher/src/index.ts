import {createServer} from 'node:http';import {createClient} from '@supabase/supabase-js';import webpush from 'web-push';import {subscriptionSchema,apnsPayload,pushPayload,retryDelay,type DeliveryOrder} from '@daqqa/delivery';import {decrypt} from './crypto.js';import {Apns} from './apns.js';
const required=['SUPABASE_URL','SUPABASE_SERVICE_ROLE_KEY','DEVICE_ENCRYPTION_KEY','VAPID_PUBLIC_KEY','VAPID_PRIVATE_KEY','VAPID_SUBJECT'];for(const name of required)if(!process.env[name])throw Error(`Missing ${name}`);
const db=createClient(process.env.SUPABASE_URL!,process.env.SUPABASE_SERVICE_ROLE_KEY!,{auth:{persistSession:false,autoRefreshToken:false}});
const apns=process.env.APNS_PRIVATE_KEY?new Apns({teamId:process.env.APPLE_TEAM_ID!,keyId:process.env.APNS_KEY_ID!,privateKey:process.env.APNS_PRIVATE_KEY,production:process.env.APNS_ENV==='production',bundleId:process.env.APPLE_BUNDLE_ID!}):null;
webpush.setVapidDetails(process.env.VAPID_SUBJECT!,process.env.VAPID_PUBLIC_KEY!,process.env.VAPID_PRIVATE_KEY!);
let stopping=false,lastPoll=0,lastCleanup=0;
async function send(job:any){const start=Date.now();let code=0;let outcome='failed';
 try{
  const [{data:o,error:oe},{data:device,error:de}]=await Promise.all([db.from('orders').select('*,branches(tenants(name,name_ar,notification_locale))').eq('id',job.order_id).single(),db.from('devices').select('*').eq('id',job.device_id).single()]);
  if(oe||de)throw Error('LOOKUP_FAILED');
  if(!device.active){outcome='gone';throw Error('DEVICE_GONE')}

  if(o.version!==job.version){outcome='superseded'}else{
   const sub=subscriptionSchema.parse(decrypt(device.encrypted_payload,process.env.DEVICE_ENCRYPTION_KEY!));
   const order:DeliveryOrder={...o,cafe_name:o.branches.tenants.name,cafe_name_ar:o.branches.tenants.name_ar,notification_locale:o.branches.tenants.notification_locale,updated_at:o.ended_at||o.ready_at||o.preparing_at||o.created_at,tracking_started_at:sub.platform==='ios_live_activity'?sub.startedAt:undefined};
   if(sub.platform==='web_push'){
    // Send a quiet Preparing update and the visible Ready/terminal messages.
    if(!['preparing','ready','collected','cancelled','expired'].includes(o.status)){outcome='superseded'}else{
     try{const r=await webpush.sendNotification(sub.subscription,JSON.stringify(pushPayload(order,order.notification_locale||sub.locale)),{TTL:600,urgency:o.status==='ready'?'high':'normal',topic:o.id.replaceAll('-',''),timeout:10000});code=r.statusCode}catch(e:any){code=e.statusCode||0}
    }
   }else{if(!apns)throw Error('APNS_NOT_CONFIGURED');code=await apns.send(sub.token,sub.target,apnsPayload(order,order.notification_locale||sub.locale,sub.startedAt),['ready','preparing'].includes(o.status))}
   if(outcome!=='superseded')outcome=code>=200&&code<300?'accepted':code===404||code===410?'gone':'failed';
  }
 }catch{/* Never log endpoint, token, order URL, payload or provider response body. */}
 const retry=outcome==='failed'&&(code===0||code===429||code>=500)&&job.attempt<6;
 const {error}=await db.from('delivery_jobs').update({status:retry?'pending':outcome,provider_code:String(code||'unavailable'),latency_ms:Date.now()-start,available_at:new Date(Date.now()+retryDelay(job.attempt)).toISOString(),lease_id:null,lease_until:null}).eq('id',job.id).eq('lease_id',job.lease_id);
 await db.from('deliveries').insert({order_id:job.order_id,device_id:job.device_id,version:job.version,attempt:job.attempt,status:outcome,provider_code:String(code||'unavailable'),latency_ms:Date.now()-start});
 if(error)console.error(JSON.stringify({event:'delivery_log_failed'}));
 if(outcome==='gone')await db.from('devices').update({active:false,encrypted_payload:''}).eq('id',job.device_id);
 console.log(JSON.stringify({event:'provider_result',status:outcome,code,attempt:job.attempt,latency_ms:Date.now()-start}));
}
async function loop(){while(!stopping){try{if(Date.now()-lastCleanup>60000){const r=await db.rpc('cleanup_orders');if(!r.error)lastCleanup=Date.now()}const {data,error}=await db.rpc('claim_deliveries',{p_limit:20});if(error)throw error;lastPoll=Date.now();await Promise.all((data||[]).map(send))}catch{console.error(JSON.stringify({event:'poll_failed'}))}await new Promise(r=>setTimeout(r,250))}}
const server=createServer((req,res)=>{if(req.url!=='/health'){res.writeHead(404).end();return}res.writeHead(Date.now()-lastPoll<30000?200:503,{'Content-Type':'application/json'}).end(JSON.stringify({ok:Date.now()-lastPoll<30000}))});server.listen(Number(process.env.PORT||8080),'0.0.0.0');for(const signal of ['SIGTERM','SIGINT'])process.on(signal,()=>{stopping=true;server.close();apns?.close()});void loop();
