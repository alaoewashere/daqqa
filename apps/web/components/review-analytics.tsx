'use client';
import {useEffect,useState} from 'react';
import {reviewCopy} from '@/lib/review-copy';
import type {AppLocale} from '@/lib/i18n';
import type {feedbackTags} from '@/lib/review-contract';

type Stats={
 orders:number;
 preparation:number|null;
 pickup:number|null;
 accepted:number|null;
 average:number|null;
 googleClicks:number;
 googleUrl:string|null;
 days:{day:string;orders:number}[];
 reviews:{id:string;rating:number;tags:(typeof feedbackTags)[number][];created_at:string}[];
};

const calendarCopy={
 ar:{previous:'الشهر السابق',next:'الشهر التالي',orders:'طلب',outside:'خارج الفترة',legend:'الرقم يوضح عدد الطلبات في ذلك اليوم.'},
 en:{previous:'Previous month',next:'Next month',orders:'orders',outside:'Outside this period',legend:'The number shows orders placed that day.'},
 tr:{previous:'Önceki ay',next:'Sonraki ay',orders:'sipariş',outside:'Bu dönemin dışında',legend:'Sayı, o gün verilen siparişleri gösterir.'}
};

export default function ReviewAnalytics({branch,lang,owner}:{branch:string;lang:AppLocale;owner:boolean}){
 const c=reviewCopy[lang];
 const [data,setData]=useState<Stats|null>(null);
 const [error,setError]=useState(false);
 const [retry,setRetry]=useState(0);
 const [url,setUrl]=useState('');
 const [saving,setSaving]=useState(false);
 const [saveState,setSaveState]=useState<'saved'|'error'|null>(null);
 const [visibleMonth,setVisibleMonth]=useState('');

 useEffect(()=>{
  const controller=new AbortController();
  setData(null);
  setError(false);
  setSaveState(null);
  fetch(`/api/analytics?branch=${branch}`,{signal:controller.signal,cache:'no-store'})
   .then(async r=>{if(!r.ok)throw Error();const d=await r.json();setData(d);setUrl(d.googleUrl||'');setVisibleMonth(d.days?.at(-1)?.day?.slice(0,7)||'')})
   .catch(()=>{if(!controller.signal.aborted)setError(true)});
  return()=>controller.abort();
 },[branch,retry]);

 async function save(){
  setSaving(true);setSaveState(null);
  try{
   const r=await fetch('/api/branches/review-link',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({branch,url})});
   if(!r.ok)throw Error();
   setSaveState('saved');
  }catch{setSaveState('error')}finally{setSaving(false)}
 }

 const number=(n:number)=>new Intl.NumberFormat(lang,{maximumFractionDigits:1}).format(n);
 const duration=(n:number|null)=>n===null?'—':`${number(Math.floor(n/60))} ${c.minutes} ${number(Math.round(n%60))} ${c.seconds}`;

 if(error)return <div className="panel" role="alert"><p>{c.loadError}</p><button className="button" onClick={()=>setRetry(n=>n+1)}>{c.retry}</button></div>;
 if(!data)return <p role="status">{c.loading}</p>;

 const daily=[...data.days].sort((a,b)=>a.day.localeCompare(b.day));
 const availableMonths=[...new Set(daily.map(d=>d.day.slice(0,7)))];
 const today=new Date();
 const currentMonth=`${today.getFullYear()}-${String(today.getMonth()+1).padStart(2,'0')}`;
 const activeMonth=availableMonths.includes(visibleMonth)?visibleMonth:(availableMonths.at(-1)||currentMonth);
 const monthIndex=availableMonths.indexOf(activeMonth);
 const [year,month]=activeMonth.split('-').map(Number);
 const monthStart=new Date(year,month-1,1);
 const monthLabel=new Intl.DateTimeFormat(lang,{month:'long',year:'numeric'}).format(monthStart);
 const firstWeekday={ar:6,en:0,tr:1}[lang];
 const weekdayFormat=new Intl.DateTimeFormat(lang,{weekday:'short'});
 const weekdays=Array.from({length:7},(_,index)=>{
  const date=new Date(2024,0,7);
  date.setDate(date.getDate()+((firstWeekday+index)%7));
  return weekdayFormat.format(date);
 });
 const counts=new Map(daily.map(d=>[d.day,d.orders]));
 const offset=(monthStart.getDay()-firstWeekday+7)%7;
 const daysInMonth=new Date(year,month,0).getDate();
 const calendarCells:Array<{key:string;day:number;orders:number|null}|null>=Array.from({length:offset},()=>null);
 for(let day=1;day<=daysInMonth;day++){
  const key=`${activeMonth}-${String(day).padStart(2,'0')}`;
  calendarCells.push({key,day,orders:counts.has(key)?counts.get(key)!:null});
 }
 while(calendarCells.length%7)calendarCells.push(null);
 const weeks=Array.from({length:calendarCells.length/7},(_,index)=>calendarCells.slice(index*7,index*7+7));
 const localeCalendar=calendarCopy[lang];

 return <section className="review-analytics">
  <p className="muted">{c.period}</p>
  <div className="review-metrics">
   {[[c.orders,number(data.orders)],[c.prep,duration(data.preparation)],[c.pickup,duration(data.pickup)],[c.accepted,data.accepted===null?'—':`${number(data.accepted)}%`],[c.average,data.average===null?'—':`${number(data.average)} / 5`],[c.clicks,number(data.googleClicks)]].map(([label,value])=><div className="metric" key={label}><div className="metric-label">{label}</div><div className="metric-value">{value}</div></div>)}
  </div>
  <p className="small muted">{c.note}</p>

  <div className="panel">
   <div className="review-calendar-head">
    <div><h2>{c.daily}</h2><p className="small muted">{monthLabel}</p></div>
    <div className="review-calendar-controls">
     <button className="review-calendar-nav" type="button" aria-label={localeCalendar.previous} disabled={monthIndex<=0} onClick={()=>setVisibleMonth(availableMonths[monthIndex-1])}><span aria-hidden="true">‹</span></button>
     <button className="review-calendar-nav" type="button" aria-label={localeCalendar.next} disabled={monthIndex<0||monthIndex>=availableMonths.length-1} onClick={()=>setVisibleMonth(availableMonths[monthIndex+1])}><span aria-hidden="true">›</span></button>
    </div>
   </div>
   <div className="review-calendar-grid" role="grid" aria-label={monthLabel}>
    <div className="review-calendar-week-row" role="row">{weekdays.map((day,index)=><div className="review-calendar-weekday" role="columnheader" key={index}>{day}</div>)}</div>
    <div className="review-calendar-weeks" role="rowgroup">
     {weeks.map((week,index)=><div className="review-calendar-week-row" role="row" key={index}>
      {week.map((cell,dayIndex)=>cell?<div className={`review-calendar-day${cell.orders!==null&&cell.orders>0?' has-orders':''}${cell.orders===null?' no-data':''}`} role="gridcell" aria-label={cell.orders===null?`${cell.day}, ${localeCalendar.outside}`:`${cell.day}, ${number(cell.orders)} ${localeCalendar.orders}`} title={cell.orders===null?localeCalendar.outside:`${cell.day}: ${cell.orders} ${localeCalendar.orders}`} key={cell.key}>
       <span className="review-calendar-date">{number(cell.day)}</span>
       <span className="review-calendar-count">{cell.orders===null?'':number(cell.orders)}</span>
      </div>:<div className="review-calendar-empty" role="presentation" key={`empty-${index}-${dayIndex}`}/>)}
     </div>)}
    </div>
   </div>
   <p className="review-calendar-legend small muted"><span className="review-calendar-legend-dot" aria-hidden="true"/>{localeCalendar.legend}</p>
  </div>

  <div className="panel">
   <h2>{c.reviews}</h2><p className="small muted">{c.more}</p>
   {data.reviews.length?data.reviews.map(r=><article className="review-entry" key={r.id}><div className="row between"><strong>{number(r.rating)} / 5</strong><time className="small muted">{new Date(r.created_at).toLocaleDateString(lang)}</time></div><div className="review-tags">{r.tags.map(tag=><span className="badge" key={tag}>{c.tags[tag]}</span>)}</div></article>):<p className="muted">{c.empty}</p>}
  </div>

  {owner&&<form className="panel" onSubmit={e=>{e.preventDefault();void save()}}>
   <label htmlFor="google-review-link">{c.link}</label><p className="small muted">{c.optional}</p>
   <input className="field full" id="google-review-link" type="url" dir="ltr" value={url} maxLength={1000} placeholder="https://g.page/r/…/review" onChange={e=>{setUrl(e.target.value);setSaveState(null)}}/>
   <button className="button primary" disabled={saving}>{saving?c.busy:c.save}</button>
   {saveState&&<p role="status" className={saveState==='error'?'error':'muted'}>{saveState==='saved'?c.saved:c.linkError}</p>}
  </form>}
 </section>;
}
