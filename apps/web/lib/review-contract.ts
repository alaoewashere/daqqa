import {z} from 'zod';
export const feedbackTags=['easy','helpful','fast','confusing','missed_alert'] as const;
export const reviewInput=z.object({token:z.string().regex(/^[a-f0-9]{64}$/),action:z.enum(['submit','skip','google']),rating:z.number().int().min(1).max(5).optional(),tags:z.array(z.enum(feedbackTags)).max(5).default([])}).refine(v=>v.action!=='submit'||v.rating!==undefined);
export const googleReviewUrl=z.string().trim().max(1000).refine(value=>{if(value==='')return true;try{const u=new URL(value);return u.protocol==='https:'&&!u.username&&!u.password&&['g.page','maps.app.goo.gl','search.google.com','www.google.com','google.com','maps.google.com'].includes(u.hostname)}catch{return false}},'Use an HTTPS Google review link');
