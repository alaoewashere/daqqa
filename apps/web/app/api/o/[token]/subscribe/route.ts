import {subscriptionSchema} from '@daqqa/delivery';import {tokenSchema} from '@daqqa/contract';import {z} from 'zod';import {json} from '@/lib/http';import {admin,deviceReady,sealDevice} from '@/lib/devices';
export async function GET(){return json({webPush:deviceReady()&&!!process.env.NEXT_PUBLIC_VAPID_PUBLIC_KEY,publicKey:process.env.NEXT_PUBLIC_VAPID_PUBLIC_KEY||null,liveActivity:deviceReady()&&process.env.IOS_PUSH_ENABLED==='true'})}
export async function POST(request:Request,{params}:{params:Promise<{token:string}>}){
 const {token}=await params;if(!tokenSchema.safeParse(token).success)return json({error:'NOT_FOUND'},404);
 if(!deviceReady())return json({error:'NOTIFICATION_SETUP_REQUIRED'},503);
 // Capability-authenticated API (also called by App Clip, which has no browser Origin).
 const body=await request.text();if(body.length>12000)return json({error:'TOO_LARGE'},413);
 const parsed=subscriptionSchema.safeParse((()=>{try{return JSON.parse(body)}catch{return null}})());if(!parsed.success)return json({error:'INVALID_SUBSCRIPTION'},400);
 if(parsed.data.platform==='ios_live_activity'&&process.env.IOS_PUSH_ENABLED!=='true')return json({error:'IOS_SETUP_REQUIRED'},503);
 const db=admin();const {data,error}=await db.rpc('register_device',{p_token:token,p_id:parsed.data.deviceId,p_platform:parsed.data.platform,p_encrypted:sealDevice(parsed.data),p_locale:parsed.data.locale});
 if(error)return json({error:error.message.includes('DEVICE_LIMIT')?'DEVICE_LIMIT':'SUBSCRIPTION_FAILED'},error.message.includes('DEVICE_LIMIT')?409:400);
 return json({deviceId:data,subscribed:true});
}
export async function DELETE(request:Request,{params}:{params:Promise<{token:string}>}){const {token}=await params;const input=z.object({deviceId:z.uuid()}).safeParse(await request.json().catch(()=>null));if(!tokenSchema.safeParse(token).success||!input.success)return json({error:'INVALID_INPUT'},400);if(!deviceReady())return json({error:'SETUP_REQUIRED'},503);const {error}=await admin().rpc('unregister_device',{p_token:token,p_id:input.data.deviceId});return error?json({error:'UNSUBSCRIBE_FAILED'},500):json({ok:true})}
