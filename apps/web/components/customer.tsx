'use client';
import {useEffect,useRef,useState} from 'react';
import {terminal,type CustomerOrder} from '@daqqa/contract';
import {translate,type AppLocale} from '@/lib/i18n';
import Mascot from './mascot';
import NotifyButton from './notify-button';
import OrderReview from './order-review';
import ScanOrder from './scan-order';

export default function Customer({initial,token}:{initial:CustomerOrder;token:string}){
 const [order,setOrder]=useState(initial),[lang,setLang]=useState<AppLocale>('ar'),[offline,setOffline]=useState(false),[ended,setEnded]=useState(false),[sound,setSound]=useState(false);
 const audio=useRef<AudioContext|null>(null),latest=useRef(initial),etag=useRef('');
 const t=(ar:string,en:string)=>translate(lang,ar,en);

 useEffect(()=>{document.documentElement.dir=lang==='ar'?'rtl':'ltr';document.documentElement.lang=lang},[lang]);

 useEffect(()=>{
  let stopped=false,timer:ReturnType<typeof setTimeout>;
  const controller=new AbortController();
  async function tick(){
   if(terminal(latest.current.status))return;
   try{
    const response=await fetch(`/api/o/${token}`,{signal:controller.signal,cache:'no-store',headers:etag.current?{'If-None-Match':etag.current}:{}});
    if(stopped)return;
    if(response.status===404){setEnded(true);stopped=true;return;}
    if(response.status!==304){
     if(!response.ok)throw Error();
     const fresh:CustomerOrder=await response.json();
     etag.current=response.headers.get('etag')||'';
     if(fresh.version>latest.current.version){
      if(fresh.status==='ready'&&latest.current.status!=='ready'&&audio.current?.state==='running'){
       const context=audio.current,oscillator=context.createOscillator(),gain=context.createGain();
       oscillator.connect(gain);gain.connect(context.destination);
       oscillator.frequency.setValueAtTime(740,context.currentTime);oscillator.frequency.setValueAtTime(988,context.currentTime+.18);
       gain.gain.setValueAtTime(.15,context.currentTime);gain.gain.exponentialRampToValueAtTime(.001,context.currentTime+.7);
       oscillator.start();oscillator.stop(context.currentTime+.7);navigator.vibrate?.([150,100,150]);
      }
      latest.current=fresh;setOrder(fresh);
     }
    }
    setOffline(false);
   }catch{if(!stopped)setOffline(true)}
   finally{if(!stopped)timer=setTimeout(tick,document.hidden?10000:1500)}
  }
  timer=setTimeout(tick,1500);
  return()=>{stopped=true;controller.abort();clearTimeout(timer)};
 },[token]);

 async function enableSound(){
  try{audio.current??=new AudioContext();await audio.current.resume();setSound(audio.current.state==='running')}
  catch{setSound(false)}
 }

 const ready=order.status==='ready',done=terminal(order.status)||ended;
 return <main className="customer-only">
  <div className="row between" dir="ltr">
   <a className="row" dir="ltr" style={{direction:'ltr',unicodeBidi:'isolate'}} href="#" aria-label="Daqqa"><img src="/logo.svg" width="35" alt="Daqqa"/><strong>daqqa.</strong></a>
   <button className="button" onClick={()=>setLang(lang==='ar'?'en':lang==='en'?'tr':'ar')}>{lang==='ar'?'EN':lang==='en'?'TR':'العربية'}</button>
  </div>
  <div className="phone">
   <div className="phone-cafe">{t(order.cafe_name_ar,order.cafe_name)}</div>
   <div className="phone-label">{t('طلبك','YOUR ORDER')}</div>
   <div className="phone-number">{order.number}</div>
   <div className="progress"><i className="on"/><i className={order.status!=='created'?'on':''}/><i className={ready||done?'on':''}/></div>
   <div aria-live="polite">
    <h1 className="phone-status">{ended?t('انتهى رابط الطلب','This order link has ended'):ready?t('لحظتك الحلوة وصلت.','Your happy moment is here.'):order.status==='collected'?t('شكرًا لزيارتك.','Thanks for stopping by.'):order.status==='cancelled'?t('تم إلغاء الطلب','Order cancelled'):t('الأشياء الحلوة تحتاج لحظة.','Good things take a moment.')}</h1>
    <p className="phone-sub">{done?t('إذا تحتاج مساعدة، راجع الكاونتر.','Please ask the counter if you need any help.'):ready?t('طلبك جاهز. ننتظرك عند كاونتر الاستلام.','Your order is ready. Meet us at the pickup counter.'):t('نحضّر طلبك بكل حب وعناية.','We’re preparing your order with a little extra care.')}</p>
   </div>
   {order.status==='collected'?<OrderReview token={token} lang={lang} cafe={lang==='ar'?order.cafe_name_ar:order.cafe_name}/>:<Mascot shirt={order.shirt_text} ready={ready}/>}
   {!done&&<NotifyButton token={token} lang={lang}/>}
   {!done&&<section className="notification-sound">
    <p>{t('يعمل الصوت فقط عندما تبقى هذه الصفحة مفتوحة، وهو منفصل عن الإشعارات.','Sound plays only while this page is open. It is separate from push notifications.')}</p>
    <button className="button full notification-sound-button" disabled={sound} onClick={enableSound}>{sound?t('الصوت مفعّل لهذه الصفحة','Sound enabled for this page'):t('تفعيل صوت التنبيه','Enable alert sound')}</button>
   </section>}
   {offline&&<p className="notification-offline" role="status">{t('الاتصال انقطع. نحاول الاتصال مجددًا…','Connection lost. Reconnecting…')}</p>}
   {done&&<p className="notification-fallback">{t('تگدر تتابع طلبك هنا أو على شاشة الاستلام','Track your order here or on the pickup display')}</p>}
   <div id="scan-order"><ScanOrder lang={lang}/></div>
   <div className="phone-powered">{order.branch_name} · {t('دقّة بسيطة من','a little ping, by')} <b>daqqa.</b></div>
  </div>
 </main>;
}
