import {newOrderSchema} from '@daqqa/contract';
import {staffContext,sameOrigin,json,dbError} from '@/lib/http';
export async function POST(request:Request){
 if(!sameOrigin(request))return json({error:'INVALID_ORIGIN'},403);
 const ctx=await staffContext();if(ctx.error)return ctx.error;
 const result=newOrderSchema.safeParse(await request.json().catch(()=>null));if(!result.success)return json({error:'INVALID_INPUT'},400);
 const {data,error}=await ctx.db.rpc('create_order',{p_branch:result.data.branchId,p_key:result.data.idempotencyKey});
 return error?dbError(error.message):json(data,201);
}
