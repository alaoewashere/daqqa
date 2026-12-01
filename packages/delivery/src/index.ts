import {z} from 'zod';
// Allow only known push providers; never allow subscriptions to become arbitrary server fetches.
export function safePushEndpoint(value:string){try{const u=new URL(value);return u.protocol==='https:'&&!u.username&&!u.password&&!u.port&&(u.hostname==='fcm.googleapis.com'||u.hostname==='updates.push.services.mozilla.com'||u.hostname.endsWith('.push.services.mozilla.com')||u.hostname==='web.push.apple.com'||u.hostname.endsWith('.push.apple.com')||u.hostname==='wns2-par02p.notify.windows.com'||u.hostname.endsWith('.notify.windows.com'))}catch{return false}}
export const subscriptionSchema=z.discriminatedUnion('platform',[
 z.object({platform:z.literal('web_push'),deviceId:z.uuid(),locale:z.enum(['ar','en']),subscription:z.object({endpoint:z.string().max(4096).refine(safePushEndpoint),keys:z.object({p256dh:z.string().regex(/^[A-Za-z0-9_-]{87}$/),auth:z.string().regex(/^[A-Za-z0-9_-]{22}$/)})})}),
 z.object({platform:z.literal('ios_live_activity'),deviceId:z.uuid(),locale:z.enum(['ar','en']),token:z.string().regex(/^[a-f0-9]{64,512}$/),target:z.enum(['clip','app'])})
]);
export type Subscription=z.infer<typeof subscriptionSchema>;
export type DeliveryOrder={id:string;number:number;status:string;version:number;token:string;cafe_name:string;cafe_name_ar:string;updated_at:string;push_timestamp?:number};
export function pushPayload(o:DeliveryOrder,locale:string){const ar=locale==='ar';return {orderId:o.id,number:o.number,status:o.status,version:o.version,title:ar?`${o.cafe_name_ar} · طلب #${o.number}`:`${o.cafe_name} · Order #${o.number}`,body:o.status==='ready'?(ar?'طلبك جاهز للاستلام!':'Your order is ready for pickup!'):(ar?'تم إغلاق الطلب. شكرًا لزيارتك.':'Order closed. Thanks for visiting.'),url:`/o/${o.token}`,tag:`order-${o.id}`}}
// https://developer.apple.com/documentation/activitykit/starting-and-updating-live-activities-with-activitykit-push-notifications
export function apnsPayload(o:DeliveryOrder,locale:string){const end=['collected','cancelled','expired'].includes(o.status),timestamp=o.push_timestamp??Math.floor(Date.parse(o.updated_at)/1000);return {aps:{timestamp,event:end?'end':'update','content-state':{status:o.status,updatedAt:timestamp,version:o.version},...(end?{'dismissal-date':0}:{'stale-date':timestamp+900}),...(o.status==='ready'?{alert:{title:locale==='ar'?'طلبك جاهز!':'Ready for pickup!',body:locale==='ar'?`طلب #${o.number}`:`Order #${o.number}`,sound:'default'}}:{})}}}
export const retryDelay=(attempt:number,random=Math.random)=>Math.min(60000,500*2**Math.min(attempt,7))*(.75+random()*.5);
