import ScanOrder from '@/components/scan-order';
import type {Metadata} from 'next';import {customerOrder} from '@/lib/customer';import Customer from '@/components/customer';
export const dynamic='force-dynamic';
export async function generateMetadata({params}:{params:Promise<{token:string}>}):Promise<Metadata>{const {token}=await params;return {manifest:`/o/${encodeURIComponent(token)}/manifest.webmanifest`}}
export default async function OrderPage({params}:{params:Promise<{token:string}>}){const {token}=await params;try{const order=await customerOrder(token);if(!order)return <main className="auth-wrap"><div className="panel"><h1>انتهى رابط الطلب</h1><p>Order link not found or expired. Scan your next order below.</p><ScanOrder/></div></main>;return <Customer initial={order} token={token}/>}catch{return <main className="auth-wrap"><div className="panel"><h1>تعذّر الاتصال مؤقتًا</h1><p>We couldn’t load your order. Please refresh, or ask the counter for help.</p></div></main>}}
