import {NextResponse} from 'next/server';
import {supabase,configured} from './supabase';
export function json(data:unknown,status=200){return NextResponse.json(data,{status,headers:{'Cache-Control':'private, no-store'}})}
export async function staffContext(){
 if(!configured())return {error:json({error:'SETUP_REQUIRED'},503)};
 const db=await supabase();const {data:{user},error}=await db.auth.getUser();
 if(error||!user)return {error:json({error:'UNAUTHORIZED'},401)};
 return {db,user};
}
export function sameOrigin(request:Request){const expected=process.env.APP_ORIGIN||(process.env.VERCEL_PROJECT_PRODUCTION_URL?`https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}`:undefined);return !!expected&&request.headers.get('origin')===new URL(expected).origin}
export function dbError(message:string){const known=['FORBIDDEN','UNAUTHORIZED','VERSION_CONFLICT','IDEMPOTENCY_CONFLICT','INVALID_TRANSITION','ORDER_EXPIRED','RATE_LIMITED','ORDER_NUMBER_LOCKED','ORDER_NUMBER_TOO_LOW','INVALID_START_NUMBER'];const code=known.find(x=>message.includes(x));return json({error:code||'DATABASE_ERROR'},code==='FORBIDDEN'?403:code==='UNAUTHORIZED'?401:code==='RATE_LIMITED'?429:code?409:500)}
