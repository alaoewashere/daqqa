'use client';
import {useEffect,useRef,useState} from 'react';
import {translate,type AppLocale} from '@/lib/i18n';
import {NotificationGuide,OrderResumeHint} from './notification-guide';

type Device='ios-browser'|'ios-home'|'android'|'desktop';
type NotifyState='loading'|'idle'|'busy'|'enabled'|'unconfigured'|'blocked'|'dismissed'|'unsupported'|'error';
type MessageKey='enabled'|'permission'|'dismissed'|'failed'|'unsupported'|'unconfigured'|'test'|'testFailed'|'stopped';
const permissionAttemptKey='daqqa-notification-permission-requested';

function detectDevice():Device{
 const ios=/iPhone|iPad|iPod/i.test(navigator.userAgent)||(navigator.platform==='MacIntel'&&navigator.maxTouchPoints>1);
 const standalone=window.matchMedia('(display-mode: standalone)').matches||Boolean((navigator as Navigator&{standalone?:boolean}).standalone);
 if(ios)return standalone?'ios-home':'ios-browser';
 return /Android/i.test(navigator.userAgent)?'android':'desktop';
}

export default function NotifyButton({token,lang}:{token:string;lang:AppLocale}){
 const [device,setDevice]=useState<Device>('desktop');
 const [state,setState]=useState<NotifyState>('loading');
 const [message,setMessage]=useState<MessageKey|''>('');
 const [guideOpen,setGuideOpen]=useState(false);
 const [guideMode,setGuideMode]=useState<'ios'|'permission'>('ios');
 const [key,setKey]=useState('');
 const id=useRef('');
 const t=(ar:string,en:string)=>translate(lang,ar,en);

 useEffect(()=>{setDevice(detectDevice())},[]);

 useEffect(()=>{
  let live=true;
  fetch(`/api/o/${token}/subscribe`).then(r=>{if(!r.ok)throw Error('CONFIG');return r.json()}).then(config=>{
   if(!live)return;
   setKey(config.publicKey||'');
   setState(config.webPush?'idle':'unconfigured');
  }).catch(()=>{if(live){setState('error');setMessage('failed')}});
  try{id.current=localStorage.getItem(`device-${token}`)||crypto.randomUUID();localStorage.setItem(`device-${token}`,id.current)}catch{id.current=crypto.randomUUID()}
  return()=>{live=false};
 },[token]);

 useEffect(()=>{
  function refreshPermission(){
   if(typeof Notification!=='undefined'&&Notification.permission==='granted'){
    setState(current=>current==='blocked'||current==='dismissed'?'idle':current);
    setMessage(current=>current==='permission'||current==='dismissed'?'':current);
   }
  }
  window.addEventListener('focus',refreshPermission);
  document.addEventListener('visibilitychange',refreshPermission);
  return()=>{window.removeEventListener('focus',refreshPermission);document.removeEventListener('visibilitychange',refreshPermission)};
 },[]);

 async function saveSubscription(){
  await navigator.serviceWorker.register('/sw.js');
  const registration=await navigator.serviceWorker.ready;
  let subscription=await registration.pushManager.getSubscription();
  if(!subscription){
   if(!key)throw Error('MISSING_KEY');
   const encoded=key.replace(/-/g,'+').replace(/_/g,'/');
   const padded=encoded.padEnd(Math.ceil(encoded.length/4)*4,'=');
   const applicationServerKey=Uint8Array.from(atob(padded),character=>character.charCodeAt(0));
   subscription=await registration.pushManager.subscribe({userVisibleOnly:true,applicationServerKey});
  }
  const response=await fetch(`/api/o/${token}/subscribe`,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({platform:'web_push',deviceId:id.current,locale:lang,subscription:subscription.toJSON()})});
  if(!response.ok)throw Error(response.status===409?'LIMIT':'SUBSCRIBE');
  setState('enabled');setMessage('enabled');setGuideOpen(false);
 }

 async function subscribe(){
  if(device==='ios-browser'){
   setGuideMode('ios');setGuideOpen(true);return;
  }
  if(!('serviceWorker' in navigator)||!('PushManager' in window)||!('Notification' in window)){
   setState('unsupported');setMessage('unsupported');setGuideOpen(false);return;
  }
  if(Notification.permission==='denied'){
   setState('blocked');setMessage('permission');setGuideOpen(false);return;
  }
  let permission:NotificationPermission=Notification.permission;
  if(permission!=='granted'){
   let alreadyAsked=false;
   try{alreadyAsked=sessionStorage.getItem(permissionAttemptKey)==='1'}catch{}
   if(alreadyAsked){setState('dismissed');setMessage('dismissed');setGuideOpen(false);return;}
   if(device!=='ios-home'){setGuideMode('permission');setGuideOpen(true)}
   setState('busy');
   try{sessionStorage.setItem(permissionAttemptKey,'1')}catch{}
   try{permission=await Notification.requestPermission()}catch{setState('error');setMessage('failed');setGuideOpen(false);return;}
   if(permission!=='granted'){
    setState(permission==='denied'?'blocked':'dismissed');
    setMessage(permission==='denied'?'permission':'dismissed');
    setGuideOpen(false);return;
   }
  }
  setState('busy');setMessage('');
  try{await saveSubscription()}catch{setState('error');setMessage('failed');setGuideOpen(false);}
 }

 async function testNotification(){
  try{
   const registration=await navigator.serviceWorker.ready;
   await registration.showNotification(t('اختبار تنبيهات دقّة','Daqqa notification test'),{body:t('إذا ظهر هذا التنبيه، يستطيع المتصفح عرض الإشعارات.','If you can see this, your browser can display notifications.'),tag:'daqqa-notification-test',icon:'/daqqa-mascot.png'});
   setMessage('test');
  }catch{setMessage('testFailed')}
 }

 async function unsubscribe(){
  const response=await fetch(`/api/o/${token}/subscribe`,{method:'DELETE',headers:{'Content-Type':'application/json'},body:JSON.stringify({deviceId:id.current})});
  if(response.ok){setState('idle');setMessage('stopped')}
 }

 const messages:Record<AppLocale,Record<MessageKey,string>>={
  ar:{enabled:'تم تفعيل التنبيهات لهذا الطلب.',permission:'إذن الإشعارات محظور في إعدادات المتصفح. تقدر تتابع طلبك هنا.',dismissed:'أُغلقت نافذة الإذن. تقدر تتابع طلبك هنا.',failed:'تعذّر تفعيل الإشعارات. متابعة الطلب هنا مستمرة.',unsupported:'هذا المتصفح لا يدعم الإشعارات. تقدر تتابع الطلب هنا.',unconfigured:'الإشعارات غير متاحة لهذا الطلب حاليًا. تقدر تتابعه هنا.',test:'تم طلب تنبيه الاختبار.',testFailed:'تعذّر عرض تنبيه الاختبار.',stopped:'تم إيقاف إشعارات هذا الطلب.'},
  en:{enabled:'Notifications enabled for this order.',permission:'Notification permission is blocked in browser settings. You can still track your order here.',dismissed:'The permission prompt was dismissed. You can still track your order here.',failed:'Could not enable notifications. Order tracking still works here.',unsupported:'This browser cannot receive push notifications. You can still track the order here.',unconfigured:'Notifications are not available for this order yet. You can still track it here.',test:'The test notification was requested.',testFailed:'Could not display the test notification.',stopped:'Notifications stopped for this order.'},
  tr:{enabled:'Bu sipariş için bildirimler etkin.',permission:'Bildirim izni tarayıcı ayarlarında engellenmiş. Siparişinizi buradan takip edebilirsiniz.',dismissed:'İzin penceresi kapatıldı. Siparişinizi buradan takip edebilirsiniz.',failed:'Bildirimler açılamadı. Sipariş takibi burada çalışmaya devam eder.',unsupported:'Bu tarayıcı anlık bildirim alamıyor. Siparişinizi buradan takip edebilirsiniz.',unconfigured:'Bu sipariş için bildirimler henüz kullanılamıyor. Siparişinizi buradan takip edebilirsiniz.',test:'Test bildirimi istendi.',testFailed:'Test bildirimi gösterilemedi.',stopped:'Bu sipariş için bildirimler durduruldu.'}
 };

 const blocked=state==='blocked'||state==='dismissed'||state==='unsupported'||state==='error';
 const buttonDisabled=state==='loading'||state==='busy'||state==='unconfigured'||blocked;
 return <section className="notification-panel" aria-label={t('إشعارات الطلب','Order notifications')}>
  {state==='unconfigured'?<p className="notification-status" role="status">{messages[lang].unconfigured}</p>:<button className="button primary full notification-action" disabled={buttonDisabled} onClick={()=>void(state==='enabled'?unsubscribe():subscribe())} aria-describedby="notification-status">
   {state==='enabled'?t('إيقاف إشعارات الطلب','Stop order notifications'):state==='busy'?t('جارٍ التفعيل…','Enabling…'):t('نبّهني من يجهز','Notify me when ready')}
  </button>}
  <p className="notification-status" id="notification-status" role="status" aria-live="polite">{message?messages[lang][message]:''}</p>
  {device==='ios-home'&&state!=='unconfigured'&&<OrderResumeHint lang={lang}/>}
  {(device==='ios-browser'&&guideOpen||guideMode==='permission'&&guideOpen)&&<NotificationGuide lang={lang} mode={device==='ios-browser'?'ios':'permission'} open={guideOpen} onOpenChange={setGuideOpen}/>}
  <p className="notification-fallback">{t('تگدر تتابع طلبك هنا أو على شاشة الاستلام','Track your order here or on the pickup display')}</p>
  {state==='enabled'&&<button className="button full notification-test" onClick={()=>void testNotification()}>{t('اختبار التنبيه','Test notification')}</button>}
 </section>;
}
