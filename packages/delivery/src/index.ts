import {z} from 'zod';
// Allow only known push providers; never allow subscriptions to become arbitrary server fetches.
export function safePushEndpoint(value:string){try{const u=new URL(value);return u.protocol==='https:'&&!u.username&&!u.password&&!u.port&&(u.hostname==='fcm.googleapis.com'||u.hostname==='updates.push.services.mozilla.com'||u.hostname.endsWith('.push.services.mozilla.com')||u.hostname==='web.push.apple.com'||u.hostname.endsWith('.push.apple.com')||u.hostname==='wns2-par02p.notify.windows.com'||u.hostname.endsWith('.notify.windows.com'))}catch{return false}}
export const subscriptionSchema=z.discriminatedUnion('platform',[
 z.object({platform:z.literal('web_push'),deviceId:z.uuid(),locale:z.enum(['ar','en','tr']),subscription:z.object({endpoint:z.string().max(4096).refine(safePushEndpoint),keys:z.object({p256dh:z.string().regex(/^[A-Za-z0-9_-]{87}$/),auth:z.string().regex(/^[A-Za-z0-9_-]{22}$/)})})}),
 z.object({platform:z.literal('ios_live_activity'),deviceId:z.uuid(),locale:z.enum(['ar','en','tr']),token:z.string().regex(/^[a-f0-9]{64,512}$/),target:z.enum(['clip','app']),startedAt:z.number().int().nonnegative().optional()})
]);
export type Subscription=z.infer<typeof subscriptionSchema>;
export type DeliveryOrder={
 id:string;number:number;status:string;version:number;token:string;cafe_name:string;cafe_name_ar:string;
 notification_locale?:string;updated_at:string;push_timestamp?:number;created_at?:string;
 preparing_at?:string|null;ready_at?:string|null;collected_at?:string|null;ended_at?:string|null;
 tracking_started_at?:number
};
export function pushPayload(o:DeliveryOrder,locale:string){
 const lang=locale==='ar'?'ar':locale==='tr'?'tr':'en';
 const cafe=lang==='ar'?o.cafe_name_ar:o.cafe_name;
 const title=lang==='ar'?\x60${cafe} · طلب #${o.number}\x60:lang==='tr'?\x60${cafe} · Sipariş #${o.number}\x60:\x60${cafe} · Order #${o.number}\x60;
 const messages:Record<string,Record<string,string>>={
  created:{ar:'تم استلام طلبك.',en:'Your order has been received.',tr:'Siparişiniz alındı.'},
  preparing:{ar:'نحضّر طلبك بكل حب وعناية.',en:'We’re preparing your order with care.',tr:'Siparişinizi özenle hazırlıyoruz.'},
  ready:{ar:'طلبك جاهز للاستلام!',en:'Your order is ready for pickup!',tr:'Siparişiniz teslim almaya hazır!'},
  collected:{ar:'تم استلام الطلب ، شكرا لزيارتك',en:'Order closed. Thanks for visiting.',tr:'Sipariş tamamlandı. Bizi tercih ettiğiniz için teşekkürler.'},
  cancelled:{ar:'تم إلغاء الطلب.',en:'Your order was cancelled.',tr:'Siparişiniz iptal edildi.'},
  expired:{ar:'انتهت صلاحية رابط الطلب.',en:'Your order link has expired.',tr:'Sipariş bağlantınızın süresi doldu.'}
 };
 return {orderId:o.id,number:o.number,status:o.status,version:o.version,title,body:messages[o.status]?.[lang]??messages[o.status]?.en??'',url:`/o/${o.token}`,tag:`order-${o.id}`}
}
// https://developer.apple.com/documentation/activitykit/starting-and-updating-live-activities-with-activitykit-push-notifications
export function apnsPayload(o:DeliveryOrder,locale:string,trackingStartedAt?:number){
 const lang=locale==='ar'?'ar':locale==='tr'?'tr':'en';
 const end=['collected','cancelled','expired'].includes(o.status);
 const timestamp=o.push_timestamp??Math.floor(Date.parse(o.updated_at)/1000);
 const parseSeconds=(value?:string|null)=>value?Math.floor(Date.parse(value)/1000):undefined;
 const startedAt=trackingStartedAt??o.tracking_started_at??parseSeconds(o.preparing_at)??parseSeconds(o.created_at)??Math.floor(Date.parse(o.updated_at)/1000);
 const endedAt=end?(parseSeconds(o.ended_at)??parseSeconds(o.collected_at)??Math.floor(Date.parse(o.updated_at)/1000)):undefined;
 const labels:Record<string,Record<string,string>>={
  ready:{ar:'طلبك جاهز للاستلام!',en:'Ready for pickup!',tr:'Siparişiniz teslim almaya hazır!'},
  preparing:{ar:'نحضّر طلبك',en:'Preparing your order',tr:'Siparişiniz hazırlanıyor'}
 };
 const message=labels[o.status];
 const contentState:{status:string;updatedAt:number;version:number;notificationLocale:string;startedAt:number;endedAt?:number}={
  status:o.status,updatedAt:timestamp,version:o.version,notificationLocale:lang,startedAt
 };
 if(endedAt!==undefined)contentState.endedAt=endedAt;
 return {aps:{timestamp,event:end?'end':'update','content-state':contentState,...(!end?{'stale-date':timestamp+900}:{}),...(message?{alert:{title:message[lang],body:lang==='ar'?`طلب #${o.number}`:lang==='tr'?`Sipariş #${o.number}`:`Order #${o.number}`,...(o.status==='ready'?{sound:'default'}:{})}}:{})}}
}
export const retryDelay=(attempt:number,random=Math.random)=>Math.min(60000,500*2**Math.min(attempt,7))*(.75+random()*.5);
