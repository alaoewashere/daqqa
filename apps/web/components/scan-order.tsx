'use client';
import {useState} from 'react';
import type {AppLocale} from '@/lib/i18n';
export default function ScanOrder({lang='ar'}:{lang?:AppLocale}) {
 const [busy,setBusy]=useState(false),[error,setError]=useState('');
 const copy={ar:['مسح طلب جديد','صوّر كود الطلب الجديد أو اختر صورته. يمكنك استخدام نفس أيقونة Daqqa في كل زيارة.','لم نتمكن من قراءة كود Daqqa. التقط صورة واضحة للكود كاملًا وحاول مجددًا.','جارٍ قراءة الكود…'],en:['Scan new order','Photograph the new order QR or choose its image. Use this same Daqqa icon on every visit.','Could not read a Daqqa QR. Take a clear photo of the whole code and retry.','Reading QR…'],tr:['Yeni siparişi tara','Yeni sipariş QR kodunun fotoğrafını çekin veya seçin. Her ziyaretinizde aynı Daqqa simgesini kullanın.','Daqqa QR kodu okunamadı. Kodun tamamının net bir fotoğrafını çekip tekrar deneyin.','QR okunuyor…']}[lang];
 async function scan(file?:File){if(!file)return;setBusy(true);setError('');let src='';try{
 const {default:jsQR}=await import('jsqr');
 src=URL.createObjectURL(file);const img=new Image();img.src=src;await img.decode();
 const scale=Math.min(1,1600/Math.max(img.naturalWidth,img.naturalHeight));const canvas=document.createElement('canvas');canvas.width=Math.round(img.naturalWidth*scale);canvas.height=Math.round(img.naturalHeight*scale);
 const ctx=canvas.getContext('2d');if(!ctx)throw Error();ctx.drawImage(img,0,0,canvas.width,canvas.height);const pixels=ctx.getImageData(0,0,canvas.width,canvas.height);const qr=jsQR(pixels.data,pixels.width,pixels.height);if(!qr)throw Error();
 const url=new URL(qr.data);if(url.origin!==location.origin||!/^\/o\/[A-Za-z0-9_-]{22,}$/.test(url.pathname))throw Error();
 location.assign(url.pathname);
 }catch{setError(copy[2])}finally{if(src)URL.revokeObjectURL(src);setBusy(false)}}
 return <section style={{marginBlock:20}}><label className="button full" style={{cursor:busy?'wait':'pointer'}}>{busy?copy[3]:copy[0]}<input type="file" accept="image/*" capture="environment" disabled={busy} style={{position:'absolute',width:1,height:1,opacity:0}} onChange={e=>{void scan(e.target.files?.[0]);e.target.value=''}}/></label><p className="small" style={{marginTop:8}}>{copy[1]}</p>{error&&<p role="alert" className="error">{error}</p>}</section>
}
