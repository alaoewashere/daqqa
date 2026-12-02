import {test} from 'node:test';import assert from 'node:assert/strict';import {readFile} from 'node:fs/promises';import {PGlite} from '@electric-sql/pglite';
import {reviewInput,googleReviewUrl} from '../../apps/web/lib/review-contract';
test('review validation rejects unsafe links and invalid ratings',()=>{assert.equal(googleReviewUrl.safeParse('https://g.page/r/abc/review').success,true);for(const url of ['javascript:alert(1)','https://g.page.evil.test/','https://me@g.page/','http://g.page/review'])assert.equal(googleReviewUrl.safeParse(url).success,false);assert.equal(reviewInput.safeParse({token:'a'.repeat(64),action:'submit',rating:6}).success,false)});
test('reviews are scoped, immutable, anonymous after retention; metrics survive cleanup',async()=>{
 const db=new PGlite();try{
 await db.exec(`create role anon;create role authenticated;create role service_role bypassrls;create schema auth;create table auth.users(id uuid primary key);create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;grant usage on schema auth to anon,authenticated,service_role;`);
 for(const file of ['001_core.sql','002_delivery.sql','003_delivery_hardening.sql','004_device_reactivation.sql','005_notification_language.sql','006_onboarding_locale_rpc.sql','20261202184442_reviews_analytics.sql'])await db.exec(await readFile(new URL('../migrations/'+file,import.meta.url),'utf8'));
 const alice=crypto.randomUUID(),bob=crypto.randomUUID();await db.query('insert into auth.users values($1),($2)',[alice,bob]);
 async function as(user:string){await db.exec('reset role');await db.query("select set_config('request.jwt.claim.sub',$1,false)",[user]);await db.exec('set role authenticated')}
 await as(alice);const branch=(await db.query<any>("select onboard_cafe_with_locale('Cafe','مقهى','Main','Europe/Istanbul','en') id")).rows[0].id;
 await db.query('update branches set google_review_url=$1 where id=$2',['https://g.page/r/test/review',branch]);
 const o=(await db.query<any>('select * from create_order($1,$2)',[branch,crypto.randomUUID()])).rows[0];
 await assert.rejects(db.query("select record_order_review($1,'submit',5,'{}')",[o.token]));
 await db.exec('reset role;set role service_role');await assert.rejects(db.query("select record_order_review($1,'submit',5,'{}')",[o.token]));
 await db.query("select register_device($1,$2,'web_push','encrypted','en')",[o.token,crypto.randomUUID()]);
 await as(alice);for(const [i,status] of ['preparing','ready','collected'].entries())await db.query('select transition_order($1,$2,$3,$4)',[o.id,status,crypto.randomUUID(),i+1]);
 await db.exec('reset role');await db.query("update delivery_jobs set status='accepted' where order_id=$1",[o.id]);
 await db.exec('set role service_role');await db.query("select record_order_review($1,'submit',1,array['confusing'])",[o.token]);await db.query("select record_order_review($1,'submit',5,array['fast'])",[o.token]);
 const invitation=(await db.query<any>("select record_order_review($1,'google') result",[o.token])).rows[0].result;assert.equal(invitation.googleUrl,'https://g.page/r/test/review');assert.equal(invitation.rating,1);
 await db.query("select record_order_review($1,'google')",[o.token]);
 await as(alice);const stats=(await db.query<any>('select branch_review_analytics($1) a',[branch])).rows[0].a;assert.equal(stats.orders,1);assert.equal(stats.average,1);assert.equal(stats.googleClicks,1);assert.equal(stats.accepted,100);assert.equal(stats.days.length,30);assert.equal(stats.reviews.length,1);
 await as(bob);await db.query("select onboard_cafe('Other','آخر','Other','Europe/Istanbul')");assert.equal((await db.query('select * from order_reviews')).rows.length,0);assert.equal((await db.query('select * from branch_daily_stats')).rows.length,0);await assert.rejects(db.query('select branch_review_analytics($1)',[branch]));assert.equal((await db.query("update branches set google_review_url=null where id=$1 returning id",[branch])).rows.length,0);
 await db.exec('reset role;set role anon');await assert.rejects(db.query('select * from order_reviews'));await assert.rejects(db.query("select record_order_review($1,'submit',5,'{}')",[o.token]));
 await db.exec('reset role');await db.query('delete from orders where id=$1',[o.id]);assert.equal((await db.query<any>('select order_id from order_reviews')).rows[0].order_id,null);
 await as(alice);const after=(await db.query<any>('select branch_review_analytics($1) a',[branch])).rows[0].a;assert.equal(after.orders,1);assert.equal(after.average,1);assert.equal(after.accepted,100);
 }finally{await db.close()}
});
