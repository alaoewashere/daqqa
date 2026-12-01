import 'server-only';
import {createClient} from '@supabase/supabase-js';import {createCipheriv,randomBytes} from 'node:crypto';
export const deviceReady=()=>!!process.env.SUPABASE_SERVICE_ROLE_KEY&&/^[a-f0-9]{64}$/i.test(process.env.DEVICE_ENCRYPTION_KEY||'');
export function admin(){if(!deviceReady())throw Error('NOTIFICATION_SETUP_REQUIRED');return createClient(process.env.NEXT_PUBLIC_SUPABASE_URL!,process.env.SUPABASE_SERVICE_ROLE_KEY!,{auth:{persistSession:false,autoRefreshToken:false}})}
export function sealDevice(value:unknown){const iv=randomBytes(12),c=createCipheriv('aes-256-gcm',Buffer.from(process.env.DEVICE_ENCRYPTION_KEY!,'hex'),iv),body=Buffer.concat([c.update(JSON.stringify(value),'utf8'),c.final()]);return Buffer.concat([iv,c.getAuthTag(),body]).toString('base64url')}
