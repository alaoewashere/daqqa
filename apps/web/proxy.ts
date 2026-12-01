import {createServerClient} from '@supabase/ssr';
import {NextResponse,type NextRequest} from 'next/server';
// https://supabase.com/docs/guides/auth/server-side/creating-a-client
export async function proxy(request:NextRequest){
 if(!process.env.NEXT_PUBLIC_SUPABASE_URL||!process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY)return NextResponse.next();
 let response=NextResponse.next({request});
 const db=createServerClient(process.env.NEXT_PUBLIC_SUPABASE_URL,process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY,{cookieOptions:{httpOnly:true,sameSite:'lax',secure:process.env.NODE_ENV==='production'},cookies:{getAll:()=>request.cookies.getAll(),setAll:values=>{values.forEach(({name,value})=>request.cookies.set(name,value));response=NextResponse.next({request});values.forEach(({name,value,options})=>response.cookies.set(name,value,options))}}});
 await db.auth.getUser();
 response.headers.set('Cache-Control','private, no-store');return response;
}
export const config={matcher:['/','/login','/onboarding','/api/orders/:path*','/api/workspace']};
