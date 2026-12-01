import {supabase} from './supabase';
export async function workspace(){const db=await supabase();
 const {data:staff,error:staffError}=await db.from('staff').select('*').maybeSingle();if(staffError)throw new Error('WORKSPACE_UNAVAILABLE');if(!staff)return null;
 const [tenant,branches,orders,deliveries]=await Promise.all([db.from('tenants').select('*').eq('id',staff.tenant_id).single(),db.from('branches').select('*').order('created_at'),db.from('orders').select('*').gt('expires_at',new Date().toISOString()).order('created_at',{ascending:false}).limit(500),db.from('delivery_jobs').select('order_id,version,status').order('created_at',{ascending:false}).limit(1500)]);
 if(tenant.error||branches.error||orders.error)throw new Error('WORKSPACE_UNAVAILABLE');
 return {staff,tenant:tenant.data,branches:branches.data,orders:orders.data,deliveries:deliveries.data||[]};
}
