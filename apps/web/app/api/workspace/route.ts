import {staffContext,json} from '@/lib/http';import {workspace} from '@/lib/workspace';
export async function GET(){const ctx=await staffContext();if(ctx.error)return ctx.error;try{return json(await workspace())}catch{return json({error:'WORKSPACE_UNAVAILABLE'},503)}}
