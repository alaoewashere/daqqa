import type {AppLocale} from '@/lib/i18n';
import {translate} from '@/lib/i18n';

type GuideMode='ios'|'permission';
type GuideDevice='ios-browser'|'ios-home'|'android'|'desktop';

function Glyph({name}:{name:'share'|'back'|'forward'|'book'|'plus'|'home'|'bell'|'lock'|'arrow'|'cursor'}){
 const common={className:'notification-glyph',viewBox:'0 0 24 24',fill:'none',stroke:'currentColor',strokeWidth:'1.8',strokeLinecap:'round' as const,strokeLinejoin:'round' as const,focusable:'false' as const};
 switch(name){
  case 'share':return <svg {...common}><path d="M12 15V3m0 0L7.5 7.5M12 3l4.5 4.5"/><path d="M5 12v7a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-7"/></svg>;
  case 'back':return <svg {...common}><path d="m15 18-6-6 6-6"/></svg>;
  case 'forward':return <svg {...common}><path d="m9 18 6-6-6-6"/></svg>;
  case 'book':return <svg {...common}><path d="M12 7v14M3 5.5A2.5 2.5 0 0 1 5.5 3H12v18H5.5A2.5 2.5 0 0 0 3 23zM21 5.5A2.5 2.5 0 0 0 18.5 3H12v18h6.5A2.5 2.5 0 0 1 21 23z"/></svg>;
  case 'plus':return <svg {...common}><path d="M12 5v14M5 12h14"/><rect x="3" y="3" width="18" height="18" rx="4"/></svg>;
  case 'home':return <svg {...common}><path d="m3 10 9-7 9 7v10a1 1 0 0 1-1 1h-5v-7h-6v7H4a1 1 0 0 1-1-1z"/></svg>;
  case 'bell':return <svg {...common}><path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9M10 21h4"/></svg>;
  case 'lock':return <svg {...common}><rect x="4" y="10" width="16" height="11" rx="2"/><path d="M8 10V7a4 4 0 1 1 8 0v3"/></svg>;
  case 'arrow':return <svg {...common}><path d="M4 12h15m-6-6 6 6-6 6"/></svg>;
  case 'cursor':return <svg {...common} fill="currentColor" stroke="white" strokeWidth="1"><path d="m5 2 13 11-6 1 3 6-3 1-3-6-4 5z"/></svg>;
 }
}

function ShareArtwork(){
 return <div className="notification-art notification-art-share" aria-hidden="true">
  <div className="ios-toolbar"><span className="ios-toolbar-control"><Glyph name="back"/></span><span className="ios-toolbar-control"><Glyph name="forward"/></span><span className="ios-toolbar-control ios-share-highlight"><Glyph name="share"/><i className="notification-rays"/></span><span className="ios-toolbar-control"><Glyph name="book"/></span></div>
 </div>
}

function AddToHomeArtwork({label,openAsWebApp,addLabel}:{label:string;openAsWebApp:string;addLabel:string}){
 return <div className="notification-art notification-art-home" aria-hidden="true">
  <div className="ios-share-sheet ios-add-sheet">
   <span className="ios-sheet-grabber"/>
   <div className="ios-home-row"><span className="ios-home-icon"><Glyph name="plus"/></span><span className="ios-home-label">{label}</span><span className="ios-home-chevron">›</span></div>
   <div className="ios-webapp-row"><span>{openAsWebApp}</span><span className="ios-switch" aria-hidden="true"><i/></span></div>
   <div className="ios-add-row"><span className="ios-add-button">{addLabel}</span><i className="notification-pointer"><Glyph name="cursor"/></i></div>
  </div>
 </div>
}

function OpenDaqqaArtwork({appName,orderLabel,notify,allow}:{appName:string;orderLabel:string;notify:string;allow:string}){
 return <div className="notification-art notification-art-open" aria-hidden="true">
  <div className="daqqa-home-icon"><span className="daqqa-app-icon"><img src="/logo.svg" alt=""/></span><span>{appName}</span></div>
  <Glyph name="arrow"/>
  <div className="daqqa-order-screen"><span className="daqqa-order-label">{orderLabel}</span><span className="daqqa-notify-chip"><Glyph name="bell"/>{notify}</span><span className="daqqa-allow-chip">{allow}</span></div>
 </div>
}

function PermissionArtwork({allow,caption}:{allow:string;caption:string}){
 return <div className="permission-art" aria-hidden="true">
  <div className="permission-caption">{caption}</div>
  <div className="permission-browser">
   <div className="permission-browser-top"><span className="browser-lights"><i/><i/><i/></span><span className="permission-site"><Glyph name="lock"/> daqqa.</span></div>
   <div className="permission-dialog"><span className="permission-bell"><Glyph name="bell"/></span><span className="permission-site-name">Daqqa</span><span className="permission-allow-chip">{allow}</span><i className="permission-pointer"><Glyph name="cursor"/></i></div>
  </div>
 </div>
}

export function NotificationGuide({lang,mode,open,onOpenChange}:{lang:AppLocale;mode:GuideMode;open:boolean;onOpenChange:(open:boolean)=>void}){
 const t=(ar:string,en:string)=>translate(lang,ar,en);
 const useArabicReferenceArt=mode==='ios'&&lang==='ar';
 const addToHome=t('إضافة','Add to Home Screen');
 const allow=t('السماح','Allow');
 const appName=t('دقّة','Daqqa');
 const steps=[
  {label:t('اضغط «مشاركة»','Tap Share'),art:useArabicReferenceArt?<img src="/notification-guide/step-1.jpg" width={640} height={180} alt=""/>:<ShareArtwork/>},
  {label:t('اختر «إضافة إلى الشاشة الرئيسية»، واترك «فتح كتطبيق ويب» مفعّلًا إذا ظهر، ثم اضغط «إضافة»','Choose “Add to Home Screen,” keep “Open as Web App” on if shown, then tap Add'),art:useArabicReferenceArt?<img src="/notification-guide/step-2.jpg" width={651} height={180} alt=""/>:<AddToHomeArtwork label={addToHome} openAsWebApp={t('فتح كتطبيق ويب','Open as Web App')} addLabel={t('إضافة','Add')}/>},
  {label:t('افتح دقّة، وابحث عن نفس الطلب، واضغط «نبّهني من يجهز»، ثم «السماح»','Open Daqqa, find this same order, tap “Notify me when ready,” then tap “Allow”'),art:useArabicReferenceArt?<img src="/notification-guide/step-3.jpg" width={623} height={180} alt=""/>:<OpenDaqqaArtwork appName={appName} orderLabel={t('نفس الطلب','Same order')} notify={t('نبّهني','Notify')} allow={allow}/>}
 ];
 return <details className={`notification-guide${useArabicReferenceArt?' notification-guide-reference':''}`} open={open} onToggle={event=>onOpenChange(event.currentTarget.open)}>
  <summary>{t('خطوات تفعيل التنبيه','Notification steps')}</summary>
  {mode==='ios'?<>
   <div className="notification-shortcut"><img src="/logo.svg" alt=""/><p>{t('إذا دقّة مضافة للشاشة الرئيسية، افتحها وتابع هذا الطلب. إذا ما ظهر، امسح QR الطلب مرة ثانية.','Already have Daqqa on your Home Screen? Open it to resume this order. If it is not there, scan the order QR again.')} <a href="#scan-order">{t('مسح QR مرة ثانية','Scan QR again')}</a></p></div>
   <ol className="notification-steps" dir={lang==='ar'?'rtl':'ltr'}>{steps.map((step,index)=><li className="notification-step" key={index}><div className="notification-step-art">{step.art}</div><p className="notification-step-copy"><span className="notification-step-number">{index+1}</span><span>{step.label}</span></p></li>)}</ol>
  </>:<div className="permission-guide" dir={lang==='ar'?'rtl':'ltr'}><PermissionArtwork allow={allow} caption={t('رسم توضيحي — تختلف نافذة الإذن حسب المتصفح','Illustration — permission prompts vary by browser')}/><p className="permission-hint">{t('اضغط «السماح»','Select “Allow”')}</p></div>}
 </details>
}

export function NotificationHelp({lang,device}:{lang:AppLocale;device:GuideDevice}){
 const t=(ar:string,en:string)=>translate(lang,ar,en);
 const browserPrompt=device==='desktop'||device==='android';
 const instruction=browserPrompt
  ?t('إذا ظهرت نافذة الإذن، اضغط «السماح». إذا كانت الإشعارات محظورة، اسمح بها من إعدادات الموقع في المتصفح.','If the browser asks, select “Allow”. If notifications are blocked, allow this site in browser settings.')
  :device==='ios-browser'
   ?t('في Safari على الآيفون، أضف دقّة إلى الشاشة الرئيسية ثم افتح نفس الطلب هناك.','On iPhone Safari, add Daqqa to the Home Screen and reopen this same order there.')
   :t('على الآيفون، افتح دقّة من الشاشة الرئيسية وتابع نفس الطلب.','On iPhone, open Daqqa from the Home Screen and resume the same order.');
 return <div className="notification-help-body" dir={lang==='ar'?'rtl':'ltr'}>
  {browserPrompt&&<div className="notification-help-main">
   <PermissionArtwork allow={t('السماح','Allow')} caption={t('رسم توضيحي لنافذة إذن المتصفح','Illustration — browser permission prompt')}/>
   <p className="notification-help-instruction">{instruction}</p>
  </div>}
  {!browserPrompt&&<p className="notification-help-instruction">{instruction}</p>}
  <p className="notification-help-secondary">{t('قد يخفي الوضع الصامت أو التركيز / عدم الإزعاج التنبيه أو صوته. تظل متابعة الطلب متاحة هنا أو على شاشة الاستلام.','Silent mode or Focus / Do Not Disturb may hide the alert or its sound. Order tracking remains available here or on the pickup display.')}</p>
 </div>;
}

export function OrderResumeHint({lang}:{lang:AppLocale}){
 const t=(ar:string,en:string)=>translate(lang,ar,en);
 return <div className="notification-resume"><img src="/daqqa-mascot.png" alt=""/><p>{t('يفترض أن يفتح دقّة نفس الطلب. إذا ما ظهر، امسح QR الطلب أدناه.','Daqqa should reopen this order. If it does not appear, scan the order QR below.')} <a href="#scan-order">{t('مسح QR مرة ثانية','Scan QR again')}</a></p></div>
}
