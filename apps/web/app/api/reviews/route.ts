import {json,sameOrigin} from '@/lib/http';
import {admin,deviceReady} from '@/lib/devices';
import {reviewInput} from '@/lib/review-contract';
export async function POST(request:Request){
 if(!sameOrigin(request))return json({error:'FORBIDDEN'},403);
 if(!deviceReady())return json({error:'SETUP_REQUIRED'},503);
 const text=await request.text();if(text.length>2000)return json({error:'TOO_LARGE'},413);
 let body;try{body=JSON.parse(text)}catch{return json({error:'INVALID_INPUT'},400)}
 const input=reviewInput.safeParse(body);if(!input.success)return json({error:'INVALID_INPUT'},400);
 const {token,action,rating,tags}=input.data;
 const {data,error}=await admin().rpc('record_order_review',{p_token:token,p_action:action,p_rating:rating??null,p_tags:[...new Set(tags)]});
 return error?json({error:'REVIEW_UNAVAILABLE'},409):json(data);
}
