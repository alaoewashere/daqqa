import {NextResponse} from 'next/server';

export const dynamic='force-dynamic';

export async function GET(_request:Request,{params}:{params:Promise<{token:string}>}){
 const {token}=await params;
 const orderUrl=`/o/${encodeURIComponent(token)}`;
 return NextResponse.json({
  id:orderUrl,
  name:'Daqqa — Digital Pager',
  short_name:'Daqqa',
  start_url:orderUrl,
  scope:orderUrl,
  display:'standalone',
  background_color:'#FFF9F1',
  theme_color:'#F66A50',
  icons:[{src:'/daqqa-mascot.png',sizes:'1024x1024',type:'image/png',purpose:'any'}]
 },{headers:{'Cache-Control':'private, no-store'}});
}
