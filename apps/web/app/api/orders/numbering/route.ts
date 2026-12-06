import {z} from 'zod';
import {orderNumberingSchema} from '@daqqa/contract';
import {dbError,json,sameOrigin,staffContext} from '@/lib/http';

const branchSchema=z.uuid();

export async function GET(request:Request){
 const ctx=await staffContext();if(ctx.error)return ctx.error;
 const branchId=branchSchema.safeParse(new URL(request.url).searchParams.get('branchId'));
 if(!branchId.success)return json({error:'INVALID_INPUT'},400);
 const {data,error}=await ctx.db.rpc('order_numbering',{p_branch:branchId.data});
 if(error)return dbError(error.message);
 const state=Array.isArray(data)?data[0]:data;
 return json({nextNumber:state?.next_number??1,canSetStart:state?.can_set_start??false});
}

export async function POST(request:Request){
 if(!sameOrigin(request))return json({error:'INVALID_ORIGIN'},403);
 const ctx=await staffContext();if(ctx.error)return ctx.error;
 const parsed=orderNumberingSchema.safeParse(await request.json().catch(()=>null));
 if(!parsed.success)return json({error:'INVALID_INPUT'},400);
 const {data,error}=await ctx.db.rpc('set_order_start',{p_branch:parsed.data.branchId,p_start_number:parsed.data.startNumber});
 return error?dbError(error.message):json({nextNumber:data,canSetStart:false});
}
