'use client';
import {useState} from 'react';
import type {AppLocale} from '@/lib/i18n';
export default function ScanOrder({lang='ar'}:{lang?:AppLocale}) {
 type ScanError='decode'|'image'|'link';
 const [busy,setBusy]=useState(false),[error,setError]=useState<ScanError|null>(null);
 const scanErrors:Record<AppLocale,Record<ScanError,string>>={
 ar:{decode:'لم نتمكن من قراءة كود Daqqa. التقط صورة واضحة للكود كاملًا وحاول مجددًا.',image:'تعذّر فتح الصورة. اختر صورة بصيغة JPEG أو PNG وحاول مجددًا.',link:'الكود مقروء، لكنه ليس رابط طلب من موقع Daqqa الحالي.'},
 en:{decode:'Could not read a Daqqa QR. Take a clear photo of the whole code and retry.',image:'Could not open this image. Choose a JPEG or PNG photo and retry.',link:'The QR was read, but it is not an order link from this Daqqa site.'},
 tr:{decode:'Daqqa QR kodu okunamadı. Kodun tamamının net bir fotoğrafını çekip tekrar deneyin.',image:'Görsel açılamadı. JPEG veya PNG fotoğrafı seçip tekrar deneyin.',link:'QR okundu, ancak bu Daqqa sitesine ait bir sipariş bağlantısı değil.'}
 };
 const copy={ar:['مسح طلب جديد','صوّر كود الطلب الجديد أو اختر صورته. يمكنك استخدام نفس أيقونة Daqqa في كل زيارة.','لم نتمكن من قراءة كود Daqqa. التقط صورة واضحة للكود كاملًا وحاول مجددًا.','جارٍ قراءة الكود…'],en:['Scan new order','Photograph the new order QR or choose its image. Use this same Daqqa icon on every visit.','Could not read a Daqqa QR. Take a clear photo of the whole code and retry.','Reading QR…'],tr:['Yeni siparişi tara','Yeni sipariş QR kodunun fotoğrafını çekin veya seçin. Her ziyaretinizde aynı Daqqa simgesini kullanın.','Daqqa QR kodu okunamadı. Kodun tamamının net bir fotoğrafını çekip tekrar deneyin.','QR okunuyor…']}[lang];
 async function scan(file?:File){if(!file)return;setBusy(true);setError(null);let src='';try{
 const {default:jsQR}=await import('jsqr');
 src=URL.createObjectURL(file);const img=new Image();
 await new Promise<void>((resolve,reject)=>{img.onload=()=>resolve();img.onerror=()=>reject(new Error('image'));img.src=src});
 let decoded:string|null=null;
 // Screen photographs can contain moiré: retry at different resolutions and crops.
 const regions=[{x:0,y:0,w:img.naturalWidth,h:img.naturalHeight},{x:img.naturalWidth*.1,y:img.naturalHeight*.2,w:img.naturalWidth*.8,h:img.naturalHeight*.6}];
 for(const region of regions){
 for(const max of [1600,1000,700,2200]){
 const scale=Math.min(1,max/Math.max(region.w,region.h));const canvas=document.createElement('canvas');canvas.width=Math.max(1,Math.round(region.w*scale));canvas.height=Math.max(1,Math.round(region.h*scale));
 const ctx=canvas.getContext('2d',{willReadFrequently:true});if(!ctx)throw Error('image');
 ctx.fillStyle='#fff';ctx.fillRect(0,0,canvas.width,canvas.height);
 ctx.drawImage(img,region.x,region.y,region.w,region.h,0,0,canvas.width,canvas.height);
 const pixels=ctx.getImageData(0,0,canvas.width,canvas.height);
 const qr=jsQR(pixels.data,pixels.width,pixels.height,{inversionAttempts:'attemptBoth'});
 if(qr){decoded=qr.data;break}
 await new Promise(resolve=>setTimeout(resolve,0));
 }if(decoded)break;
 }
 if(!decoded)throw Error('decode');
 let url:URL;try{url=new URL(decoded)}catch{throw Error('link')}
 if(url.origin!==location.origin||!/^\/o\/[a-f0-9]{64}\/?$/.test(url.pathname))throw Error('link');

 location.assign(url.pathname);
 }catch(e){const kind=e instanceof Error?e.message:'unknown';setError(kind==='image'?'image':kind==='link'?'link':'decode')}finally{if(src)URL.revokeObjectURL(src);setBusy(false)}}
 return <section style={{marginBlock:20}}><label className="button full" style={{cursor:busy?'wait':'pointer'}}>{busy?copy[3]:copy[0]}<input type="file" accept="image/*" capture="environment" disabled={busy} style={{position:'absolute',width:1,height:1,opacity:0}} onChange={e=>{void scan(e.target.files?.[0]);e.target.value=''}}/></label><p className="small" style={{marginTop:8}}>{copy[1]}</p>{error&&<p role="alert" className="error">{scanErrors[lang][error]}</p>}</section>
}
