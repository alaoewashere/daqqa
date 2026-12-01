import {transitionSchema} from '@daqqa/contract';
import {z} from 'zod';
import {staffContext,sameOrigin,json,dbError} from '@/lib/http';
export async function POST(request:Request,{params}:{params:Promise<{id:string}>}){
 if(!sameOrigin(request))return json({error:'INVALID_ORIGIN'},403);
 const ctx=await staffContext();if(ctx.error)return ctx.error;
 const {id}=await params;if(!z.uuid().safeParse(id).success)return json({error:'INVALID_INPUT'},400);
 const result=transitionSchema.safeParse(await request.json().catch(()=>null));if(!result.success)return json({error:'INVALID_INPUT'},400);
 const {to,idempotencyKey,expectedVersion}=result.data;
 const {data,error}=await ctx.db.rpc('transition_order',{p_order:id,p_to:to,p_key:idempotencyKey,p_expected_version:expectedVersion});
 return error?dbError(error.message):json(data);
}
